import 'package:flutter/material.dart';

enum AppLanguage {
  system('system', '跟随系统 / Follow System', null),
  zh('zh', '简体中文', Locale('zh', 'CN')),
  zhTW('zh_TW', '繁體中文', Locale('zh', 'TW')),
  en('en', 'English', Locale('en', 'US')),
  ja('ja', '日本語', Locale('ja', 'JP')),
  ko('ko', '한국어', Locale('ko', 'KR')),
  fr('fr', 'Français', Locale('fr', 'FR')),
  de('de', 'Deutsch', Locale('de', 'DE')),
  es('es', 'Español', Locale('es', 'ES')),
  ru('ru', 'Русский', Locale('ru', 'RU'));

  const AppLanguage(this.code, this.displayName, this.locale);

  final String code;
  final String displayName;
  final Locale? locale;

  static AppLanguage fromCode(String? code) {
    if (code == null || code.isEmpty) return AppLanguage.system;
    final normalized = code.replaceAll('-', '_');
    if (normalized.toLowerCase() == 'system') return AppLanguage.system;
    if (normalized.toLowerCase().startsWith('zh_')) {
      final parts = normalized.toLowerCase().split('_');
      if (parts.contains('tw') ||
          parts.contains('hk') ||
          parts.contains('mo') ||
          parts.contains('hant')) {
        return AppLanguage.zhTW;
      }
      return AppLanguage.zh;
    }
    for (final lang in AppLanguage.values) {
      if (lang.code.toLowerCase() == normalized.toLowerCase() ||
          lang.locale?.languageCode.toLowerCase() ==
              normalized.split('_').first.toLowerCase()) {
        return lang;
      }
    }
    return AppLanguage.system;
  }
}
