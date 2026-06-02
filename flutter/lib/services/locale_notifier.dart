/// 语言切换状态管理 (替代 Lua XiYuanI18n:set_language / detect_language)
library;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../i18n/app_localizations.dart';

class LocaleNotifier extends ChangeNotifier {
  static const _prefKey = 'xiyuan_locale';

  Locale _locale;

  LocaleNotifier(this._locale);

  Locale get locale => _locale;

  /// 从 SharedPreferences 加载已保存的语言设置
  static Future<Locale> loadSaved() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final tag = prefs.getString(_prefKey);
      if (tag != null) {
        final parts = tag.split('_');
        if (parts.length == 2) {
          return Locale(parts[0], parts[1]);
        }
        return Locale(parts[0]);
      }
    } catch (_) {}
    // 回退到系统语言
    return _systemLocale();
  }

  /// 获取系统语言，匹配支持列表
  static Locale _systemLocale() {
    final sys = WidgetsBinding.instance.platformDispatcher.locale;
    // 精确匹配
    for (final l in supportedLocales) {
      if (l == sys) return l;
    }
    // 语言匹配
    for (final l in supportedLocales) {
      if (l.languageCode == sys.languageCode) return l;
    }
    return const Locale('en', 'US');
  }

  /// 切换语言
  Future<void> setLocale(Locale locale) async {
    if (_locale == locale) return;
    _locale = locale;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      final tag =
          locale.countryCode != null
              ? '${locale.languageCode}_${locale.countryCode}'
              : locale.languageCode;
      await prefs.setString(_prefKey, tag);
    } catch (_) {}
  }

  /// 跟随系统语言
  Future<void> followSystem() async {
    await setLocale(_systemLocale());
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_prefKey);
    } catch (_) {}
  }
}
