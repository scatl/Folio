String? activeScrapeLanguage;

String? artworkLanguageCode(String? locale) {
  final raw = locale?.trim();
  if (raw == null || raw.isEmpty) return null;
  final code = raw.split('-').first.toLowerCase();
  return code.isEmpty ? null : code;
}

bool matchesScrapeLocale(String locale) {
  final wanted = activeScrapeLanguage;
  if (wanted == null || wanted.isEmpty) return false;
  return locale.toLowerCase() == wanted.toLowerCase();
}

const scrapeLanguageChoices = <(String, String)>[
  ('zh-CN', '简体中文'),
  ('zh-TW', '繁體中文'),
  ('en-US', 'English'),
  ('ja-JP', '日本語'),
  ('ko-KR', '한국어'),
];

String scrapeLanguageLabel(String? code) {
  if (code == null || code.isEmpty) return '';
  for (final item in scrapeLanguageChoices) {
    if (item.$1.toLowerCase() == code.toLowerCase()) return item.$2;
  }
  return code;
}
