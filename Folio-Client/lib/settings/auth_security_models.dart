export 'package:folio/api/entity/auth_security.dart';

import 'package:folio/i18n/folio_i18n.dart';

String formatLastSeen(DateTime time) {
  final now = DateTime.now();
  final delta = now.difference(time);
  if (delta.inSeconds < 60) return folioTranslate('account.activeJustNow');
  if (delta.inMinutes < 60)
    return folioTranslate('account.activeMinutes', {'n': delta.inMinutes});
  if (delta.inHours < 24)
    return folioTranslate('account.activeHours', {'n': delta.inHours});
  if (delta.inDays < 7)
    return folioTranslate('account.activeDays', {'n': delta.inDays});
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
}

String formatLogTime(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
}

String platformLabel(String platform) {
  final value = platform.trim().toLowerCase();
  if (value == 'web') return 'Web';
  if (value == 'android' || value.startsWith('android ')) {
    final version = value.length > 8 ? value.substring(8).trim() : '';
    return version.isEmpty ? 'Android' : 'Android $version';
  }
  if (value == 'ios' || value.startsWith('ios ')) {
    final version = value.length > 4 ? value.substring(4).trim() : '';
    return version.isEmpty ? 'iOS' : 'iOS $version';
  }
  return folioTranslate('devices.unknownPlatform');
}
