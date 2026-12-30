import 'package:folio/api/entity/json_decode.dart';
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
      id: asInt(json['id']),
      deviceId: json['deviceId']?.toString() ?? '',
      name: json['name']?.toString() ?? folioTranslate('devices.unknown'),
      platform: json['platform']?.toString() ?? 'unknown',
      lastIp: json['lastIp']?.toString(),
      lastUserAgent: json['lastUserAgent']?.toString(),
      lastSeenAt:
          DateTime.tryParse(json['lastSeenAt']?.toString() ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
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
      id: asInt(json['id']),
      userId: asIntOrNull(json['userId']),
      username: json['username']?.toString() ?? '',
      success: json['success'] == true,
      failureReason: json['failureReason']?.toString(),
      deviceId: json['deviceId']?.toString(),
      deviceName: json['deviceName']?.toString(),
      ip: json['ip']?.toString(),
      userAgent: json['userAgent']?.toString(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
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
              .map(
                (item) =>
                    AuthLoginLog.fromJson(Map<String, dynamic>.from(item)),
              )
              .toList()
        : const <AuthLoginLog>[];
    return AuthLoginLogPage(
      items: items,
      page: asIntOrNull(json['page']) ?? 0,
      size: asIntOrNull(json['size']) ?? 20,
      total: asIntOrNull(json['total']) ?? items.length,
      totalPages: asIntOrNull(json['totalPages']) ?? 1,
    );
  }

  final List<AuthLoginLog> items;
  final int page;
  final int size;
  final int total;
  final int totalPages;
}
