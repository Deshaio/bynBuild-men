import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const types = {'trusted': 'موثوق', 'spam': 'مزعج (تنبيه)', 'blocked': 'محظور'};

/// Must stay in step with normalize() in ScreeningService.kt.
String normalize(String raw) {
  for (var i = 0; i < 10; i++) {
    raw = raw.replaceAll('٠١٢٣٤٥٦٧٨٩'[i], '$i').replaceAll('۰۱۲۳۴۵۶۷۸۹'[i], '$i');
  }
  final s = raw.replaceAll(RegExp(r'[^0-9+]'), '');
  if (s.startsWith('+20')) return '0${s.substring(3)}';
  if (s.startsWith('0020')) return '0${s.substring(4)}';
  if (s.startsWith('+')) return '00${s.substring(1)}';
  return s;
}

/// Operator that originally issued an Egyptian number (it may have been ported).
String? origin(String n) {
  if (n.length == 11) {
    const mobile = {'010': 'فودافون', '011': 'اتصالات (e&)', '012': 'أورنج', '015': 'المصرية للاتصالات WE'};
    final found = mobile[n.substring(0, 3)];
    if (found != null) return 'موبايل مصري • كود $found';
  }
  if (n.startsWith('00')) return 'رقم دولي';
  return null;
}

class Rule {
  Rule(this.number, this.name, this.type, this.prefix);
  final String number, name, type;
  final bool prefix;
  Map<String, dynamic> toJson() => {'n': number, 'name': name, 'type': type, 'prefix': prefix};
  factory Rule.fromJson(Map<String, dynamic> j) {
    final r = Rule(j['n'] as String, (j['name'] ?? '') as String, j['type'] as String, j['prefix'] == true);
    if (r.number.isEmpty || !types.containsKey(r.type)) throw const FormatException('bad rule');
    return r;
  }
}

final store = Store();

class Store extends ChangeNotifier {
  static const _channel = MethodChannel('caller');
  List<Rule> rules = [];
  List<Map<String, dynamic>> log = [];
  bool blockUnknown = false, blockHidden = false, role = false, notify = false, loading = true;
  String? error;

  Future<void> load() async {
    try {
      final d = (await _channel.invokeMapMethod<String, dynamic>('load'))!;
      rules = [for (final r in jsonDecode(d['rules'] as String) as List) Rule.fromJson(r as Map<String, dynamic>)];
      log = (jsonDecode(d['log'] as String) as List).cast<Map<String, dynamic>>();
      blockUnknown = d['blockUnknown'] as bool;
      blockHidden = d['blockHidden'] as bool;
      role = d['role'] as bool;
      notify = d['notify'] as bool;
      error = null;
    } catch (_) {
      error = 'تعذر قراءة البيانات';
    }
    loading = false;
    notifyListeners();
  }

  Future<bool> call(String method, [Object? args]) async {
    try {
      await _channel.invokeMethod(method, args);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _save(String key, Object value) => call('save', {'key': key, 'value': value});
  Future<void> _saveRules() async {
    notifyListeners();
    await _save('rules', jsonEncode(rules));
  }

  Future<void> setFlag(String key, bool value) async {
    key == 'blockUnknown' ? blockUnknown = value : blockHidden = value;
    notifyListeners();
    await _save(key, value);
  }

  bool _same(Rule a, Rule b) => a.number == b.number && a.prefix == b.prefix;

  Rule? find(String number) {
    Rule? best;
    for (final r in rules) {
      if (!r.prefix && r.number == number) return r;
      if (r.prefix && number.startsWith(r.number) && r.number.length > (best?.number.length ?? 0)) best = r;
    }
    return best;
  }

  Future<void> put(Rule rule, [Rule? old]) {
    // Match by value: the list is reloaded (new instances) when the app resumes.
    rules.removeWhere((r) => _same(r, rule) || (old != null && _same(r, old)));
    rules.insert(0, rule);
    return _saveRules();
  }

  Future<void> remove(Rule rule) {
    rules.removeWhere((r) => _same(r, rule));
    return _saveRules();
  }

  Future<void> clearLog() async {
    log = [];
    notifyListeners();
    await _save('log', '[]');
  }

  /// Only spam and blocked entries are shared; personal trusted names stay private.
  String export() => jsonEncode(rules.where((r) => r.type != 'trusted').toList());

  /// Adds entries that don't clash with the user's own; returns how many, or null if invalid.
  Future<int?> import(String text) async {
    try {
      final incoming = [for (final r in jsonDecode(text) as List) Rule.fromJson(r as Map<String, dynamic>)];
      var added = 0;
      for (final r in incoming) {
        if (r.type == 'trusted' || normalize(r.number) != r.number || (r.prefix && r.number.length < 3)) continue;
        if (rules.any((x) => x.number == r.number && x.prefix == r.prefix)) continue;
        rules.add(r);
        added++;
      }
      await _saveRules();
      return added;
    } catch (_) {
      return null;
    }
  }
}
