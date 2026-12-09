import 'package:folio/i18n/folio_i18n.dart';
class AuthDevice {
  const AuthDevice({
    required this.id,
    required this.deviceId,
    required this.name,
    required this.platform,
    this.lastIp,
    this.lastUserAgent,
    required this.lastSeenAt,
    required this.createdAt,
    required this.revoked,
    required this.current,
  });

  factory AuthDevice.fromJson(Map<String, dynamic> json) {
    return AuthDevice(
      id: (json['id'] as num).toInt(),
      deviceId: json['deviceId']?.toString() ?? '',
      name: json['name']?.toString() ?? folioTranslate('devices.unknown'),
      platform: json['platform']?.toString() ?? 'unknown',
      lastIp: json['lastIp']?.toString(),
      lastUserAgent: json['lastUserAgent']?.toString(),
      lastSeenAt: DateTime.tryParse(json['lastSeenAt']?.toString() ?? '')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
      revoked: json['revoked'] == true,
      current: json['current'] == true,
    );
  }

  final int id;
  final String deviceId;
  final String name;
  final String platform;
  final String? lastIp;
  final String? lastUserAgent;
  final DateTime lastSeenAt;
  final DateTime createdAt;
  final bool revoked;
  final bool current;
}

class AuthLoginLog {
  const AuthLoginLog({
    required this.id,
    this.userId,
    required this.username,
    required this.success,
    this.failureReason,
    this.deviceId,
    this.deviceName,
    this.ip,
    this.userAgent,
    required this.createdAt,
  });

  factory AuthLoginLog.fromJson(Map<String, dynamic> json) {
    return AuthLoginLog(
      id: (json['id'] as num).toInt(),
      userId: (json['userId'] as num?)?.toInt(),
      username: json['username']?.toString() ?? '',
      success: json['success'] == true,
      failureReason: json['failureReason']?.toString(),
      deviceId: json['deviceId']?.toString(),
      deviceName: json['deviceName']?.toString(),
      ip: json['ip']?.toString(),
      userAgent: json['userAgent']?.toString(),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final int id;
  final int? userId;
  final String username;
  final bool success;
  final String? failureReason;
  final String? deviceId;
  final String? deviceName;
  final String? ip;
  final String? userAgent;
  final DateTime createdAt;
}

class AuthLoginLogPage {
  const AuthLoginLogPage({
    required this.items,
    required this.page,
    required this.size,
    required this.total,
    required this.totalPages,
  });

  factory AuthLoginLogPage.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    final items = raw is List
        ? raw
            .whereType<Map>()
            .map((item) => AuthLoginLog.fromJson(Map<String, dynamic>.from(item)))
            .toList()
        : const <AuthLoginLog>[];
    return AuthLoginLogPage(
      items: items,
      page: (json['page'] as num?)?.toInt() ?? 0,
      size: (json['size'] as num?)?.toInt() ?? 20,
      total: (json['total'] as num?)?.toInt() ?? items.length,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }

  final List<AuthLoginLog> items;
  final int page;
  final int size;
  final int total;
  final int totalPages;
}

String formatLastSeen(DateTime time) {
  final now = DateTime.now();
  final delta = now.difference(time);
  if (delta.inSeconds < 60) return folioTranslate('account.activeJustNow');
  if (delta.inMinutes < 60) return folioTranslate('account.activeMinutes', {'n': delta.inMinutes});
  if (delta.inHours < 24) return folioTranslate('account.activeHours', {'n': delta.inHours});
  if (delta.inDays < 7) return folioTranslate('account.activeDays', {'n': delta.inDays});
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

