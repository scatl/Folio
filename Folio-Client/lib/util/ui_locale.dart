import 'dart:ui' as ui;

const uiLocaleFallback = 'en-US';

const uiLocaleChoices = <(String, String)>[
  ('zh-CN', '简体中文'),
  ('zh-TW', '繁體中文'),
  ('en-US', 'English'),
  ('ja-JP', '日本語'),
  ('ko-KR', '한국어'),
];

String? normalizeUiLocale(String? raw) {
  final value = raw?.trim();
  if (value == null || value.isEmpty) return null;
  for (final item in uiLocaleChoices) {
    if (item.$1.toLowerCase() == value.toLowerCase()) return item.$1;
  }
  return null;
}

String? _mapLanguageTag(String? raw) {
  final exact = normalizeUiLocale(raw);
  if (exact != null) return exact;
  final value = (raw ?? '').trim().toLowerCase().replaceAll('_', '-');
  if (value.isEmpty) return null;
  final parts = value.split('-');
  final primary = parts.isNotEmpty ? parts.first : '';
  final region = parts.length > 1 ? parts[1] : '';
  if (primary == 'zh' && (region == 'tw' || region == 'hk' || region == 'mo' || region == 'hant')) {
    return 'zh-TW';
  }
  if (primary == 'zh') return 'zh-CN';
  if (primary == 'en') return 'en-US';
  if (primary == 'ja') return 'ja-JP';
  if (primary == 'ko') return 'ko-KR';
  return null;
}

String resolveUiLocale(String? raw) => _mapLanguageTag(raw) ?? uiLocaleFallback;

String systemUiLocale() {
  final dispatcher = ui.PlatformDispatcher.instance;
  for (final locale in dispatcher.locales) {
    final mapped = _mapLanguageTag(locale.toLanguageTag());
    if (mapped != null) return mapped;
  }
  return resolveUiLocale(dispatcher.locale.toLanguageTag());
}

String effectiveUiLocale(String? preference) => normalizeUiLocale(preference) ?? systemUiLocale();

String uiLocaleLabel(String? code) {
  if (code == null || code.isEmpty) return '';
  for (final item in uiLocaleChoices) {
    if (item.$1.toLowerCase() == code.toLowerCase()) return item.$2;
  }
  return code;
}
