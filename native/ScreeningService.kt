package com.mys.meen

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.telecom.Call
import android.telecom.CallScreeningService
import org.json.JSONArray
import org.json.JSONObject

class ScreeningService : CallScreeningService() {
    override fun onScreenCall(details: Call.Details) {
        if (details.callDirection != Call.Details.DIRECTION_INCOMING) {
            respondToCall(details, CallResponse.Builder().build())
            return
        }
        val prefs = getSharedPreferences("caller", MODE_PRIVATE)
        val number = normalize(details.handle?.schemeSpecificPart ?: "")
        var action = "allowed"
        var name = ""
        try {
            if (number.isEmpty()) {
                if (prefs.getBoolean("blockHidden", false)) action = "blocked"
            } else {
                val rule = match(JSONArray(prefs.getString("rules", "[]")), number)
                if (rule != null) {
                    name = rule.optString("name")
                    action = when (rule.optString("type")) {
                        "blocked" -> "blocked"
                        "spam" -> "spam"
                        else -> "trusted"
                    }
                } else if (prefs.getBoolean("blockUnknown", false)) {
                    action = "blocked"
                }
            }
        } catch (e: Exception) {
            action = "allowed"
        }

        val block = action == "blocked"
        respondToCall(
            details,
            CallResponse.Builder()
                .setDisallowCall(block)
                .setRejectCall(block)
                .setSkipNotification(block)
                .build()
        )
        record(number, name, action)
        notifyUser(number, name, action)
    }

    /** An exact number wins over a prefix rule; among prefixes the longest wins. */
    private fun match(rules: JSONArray, number: String): JSONObject? {
        var best: JSONObject? = null
        for (i in 0 until rules.length()) {
            val r = rules.getJSONObject(i)
            val n = r.getString("n")
            if (!r.optBoolean("prefix")) {
                if (n == number) return r
            } else if (number.startsWith(n) && n.length > (best?.getString("n")?.length ?: 0)) {
                best = r
            }
        }
        return best
    }

    private fun normalize(raw: String): String {
        val s = raw.filter { it.isDigit() || it == '+' }
        return when {
            s.startsWith("+20") -> "0" + s.substring(3)
            s.startsWith("0020") -> "0" + s.substring(4)
            s.startsWith("+") -> "00" + s.substring(1)
            else -> s
        }
    }

    private fun record(number: String, name: String, action: String) {
        val prefs = getSharedPreferences("caller", MODE_PRIVATE)
        val old = try { JSONArray(prefs.getString("log", "[]")) } catch (e: Exception) { JSONArray() }
        val list = JSONArray().put(
            JSONObject().put("n", number).put("name", name).put("action", action)
                .put("t", System.currentTimeMillis())
        )
        for (i in 0 until minOf(old.length(), 99)) list.put(old.get(i))
        prefs.edit().putString("log", list.toString()).apply()
    }

    private fun notifyUser(number: String, name: String, action: String) {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel("caller", "تعريف المتصل", NotificationManager.IMPORTANCE_HIGH)
        )
        val title = when (action) {
            "blocked" -> "تم حظر مكالمة"
            "spam" -> "⚠️ احذر: رقم مزعج"
            "trusted" -> "رقم موثوق"
            else -> "رقم غير مسجل"
        }
        val shown = if (number.isEmpty()) "رقم مخفي" else number
        manager.notify(
            number.hashCode(),
            Notification.Builder(this, "caller")
                .setSmallIcon(R.drawable.ic_stat)
                .setContentTitle(title)
                .setContentText(if (name.isEmpty()) shown else "$name • $shown")
                .setAutoCancel(true)
                .build()
        )
    }
}
