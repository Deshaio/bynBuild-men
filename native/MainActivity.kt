package com.mys.meen

import android.Manifest
import android.app.NotificationManager
import android.app.role.RoleManager
import android.content.Intent
import android.net.Uri
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("caller", MODE_PRIVATE)
        val roles = getSystemService(RoleManager::class.java)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "caller")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "load" -> result.success(
                            mapOf(
                                "rules" to prefs.getString("rules", "[]"),
                                "log" to prefs.getString("log", "[]"),
                                "blockUnknown" to prefs.getBoolean("blockUnknown", false),
                                "blockHidden" to prefs.getBoolean("blockHidden", false),
                                "role" to roles.isRoleHeld(RoleManager.ROLE_CALL_SCREENING),
                                "notify" to getSystemService(NotificationManager::class.java)
                                    .areNotificationsEnabled()
                            )
                        )
                        "save" -> {
                            val key = call.argument<String>("key")!!
                            val value = call.argument<Any>("value")
                            val editor = prefs.edit()
                            if (value is Boolean) editor.putBoolean(key, value)
                            else editor.putString(key, value as String)
                            editor.apply()
                            result.success(true)
                        }
                        "requestRole" -> {
                            @Suppress("DEPRECATION")
                            startActivityForResult(
                                roles.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING), 1
                            )
                            result.success(true)
                        }
                        "requestNotify" -> {
                            if (Build.VERSION.SDK_INT >= 33) {
                                requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 2)
                            }
                            result.success(true)
                        }
                        "open" -> {
                            startActivity(Intent(Intent.ACTION_VIEW, Uri.parse(call.arguments as String)))
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Exception) {
                    result.error("failed", e.message, null)
                }
            }
    }
}
