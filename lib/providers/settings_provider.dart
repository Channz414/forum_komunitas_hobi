import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/l10n.dart';

class SettingsProvider extends ChangeNotifier {
  final SharedPreferences _prefs;
  String _lang;

  SettingsProvider(this._prefs) : _lang = _prefs.getString('lang') ?? 'id';

  String get lang => _lang;

  Future<void> setLang(String code) async {
    if (!kStrings.containsKey(code) || code == _lang) return;
    _lang = code;
    notifyListeners();
    await _prefs.setString('lang', code); // diingat walau app ditutup
  }

  // terjemahan: bahasa aktif -> Indonesia -> nama key itu sendiri
  String t(String key, [Map<String, String>? args]) {
    var s = kStrings[_lang]?[key] ?? kStrings['id']?[key] ?? key;
    args?.forEach((k, v) => s = s.replaceAll('{$k}', v));
    return s;
  }
}
