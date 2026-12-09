import 'package:android_id/android_id.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:folio/i18n/folio_i18n.dart';

/// 本机稳定设备身份：登录时上报，服务端用来做设备管理。
///
/// Android 用 Settings.Secure.ANDROID_ID（不是 Build.ID），
/// iOS 用 identifierForVendor；卸载重装通常仍相同。
/// 读不到系统标识时才回退到本地 UUID。
class DeviceIdentity {
  DeviceIdentity._(this.id, this.name, this.platform);

  static const _idKey = 'folio.device_id';

  final String id;
  final String name;
  final String platform;

  static Future<DeviceIdentity> load(SharedPreferences prefs) async {
    final stableId = await _stableSystemId();
    final cached = prefs.getString(_idKey)?.trim() ?? '';
    final id = (stableId != null && stableId.isNotEmpty)
        ? stableId
        : (cached.isNotEmpty ? cached : _newId());
    if (id != cached) {
      await prefs.setString(_idKey, id);
    }
    return DeviceIdentity._(id, await _deviceName(), await _platform());
  }

  Map<String, String> toLoginFields() => {
        'deviceId': id,
        'deviceName': name,
        'platform': platform,
      };

  /// Android SSAID / iOS IDFV；Web 与其它平台返回 null。
  static Future<String?> _stableSystemId() async {
    if (kIsWeb) return null;
    try {
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final id = (await const AndroidId().getId())?.trim() ?? '';
          return id.isEmpty ? null : id;
        case TargetPlatform.iOS:
          final id = (await DeviceInfoPlugin().iosInfo).identifierForVendor?.trim() ?? '';
          return id.isEmpty ? null : id;
        default:
          return null;
      }
    } catch (_) {
      return null;
    }
  }

  static Future<String> _platform() async {
    if (kIsWeb) return 'web';
    try {
      final plugin = DeviceInfoPlugin();
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          final release = (await plugin.androidInfo).version.release.trim();
          return release.isEmpty ? 'android' : 'android $release';
        case TargetPlatform.iOS:
          final version = (await plugin.iosInfo).systemVersion.trim();
          return version.isEmpty ? 'ios' : 'ios $version';
        default:
          return 'unknown';
      }
    } catch (_) {
      return switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.iOS => 'ios',
        _ => 'unknown',
      };
    }
  }

  static Future<String> _deviceName() async {
    if (kIsWeb) return 'Folio Web';
    try {
      final plugin = DeviceInfoPlugin();
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          return _androidName(await plugin.androidInfo);
        case TargetPlatform.iOS:
          return _iosName(await plugin.iosInfo);
        case TargetPlatform.windows:
          final info = await plugin.windowsInfo;
          final label = info.computerName.trim();
          return label.isEmpty ? folioTranslate('device.windows') : label;
        case TargetPlatform.macOS:
          final info = await plugin.macOsInfo;
          final label = info.computerName.trim();
          return label.isEmpty ? folioTranslate('device.mac') : label;
        case TargetPlatform.linux:
          final info = await plugin.linuxInfo;
          final label = (info.prettyName).trim();
          return label.isEmpty ? folioTranslate('device.linux') : label;
        default:
          return 'Folio Client';
      }
    } catch (_) {
      return _fallbackName();
    }
  }

  static String _androidName(AndroidDeviceInfo info) {
    final brand = _cleanBrand(info.brand.isNotEmpty ? info.brand : info.manufacturer);
    final model = info.model.trim();
    if (brand.isEmpty && model.isEmpty) return folioTranslate('device.android');
    if (brand.isEmpty) return model;
    if (model.isEmpty) return brand;
    if (model.toLowerCase().startsWith(brand.toLowerCase())) return model;
    return '$brand $model';
  }

  static String _iosName(IosDeviceInfo info) {
    final name = info.name.trim();
    if (name.isNotEmpty) return name;
    final model = info.modelName.trim().isNotEmpty ? info.modelName.trim() : info.model.trim();
    return model.isEmpty ? folioTranslate('device.ios') : model;
  }

  /// 常见品牌写成更易读的中文/规范名；读不到营销名时仍会带上系统 model。
  static String _cleanBrand(String raw) {
    final value = raw.trim();
    if (value.isEmpty) return '';
    return switch (value.toLowerCase()) {
      'xiaomi' || 'redmi' => folioTranslate('device.brand.xiaomi'),
      'huawei' => folioTranslate('device.brand.huawei'),
      'honor' => folioTranslate('device.brand.honor'),
      'oppo' => 'OPPO',
      'vivo' => 'vivo',
      'oneplus' => folioTranslate('device.brand.oneplus'),
      'realme' => 'realme',
      'samsung' => folioTranslate('device.brand.samsung'),
      'google' => 'Google',
      'meizu' => folioTranslate('device.brand.meizu'),
      _ => value[0].toUpperCase() + value.substring(1),
    };
  }

  static String _fallbackName() {
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => folioTranslate('device.android'),
      TargetPlatform.iOS => folioTranslate('device.ios'),
      TargetPlatform.windows => folioTranslate('device.windows'),
      TargetPlatform.macOS => folioTranslate('device.mac'),
      TargetPlatform.linux => folioTranslate('device.linux'),
      _ => 'Folio Client',
    };
  }

  static String _newId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    final rand = now.hashCode.toRadixString(16);
    return '${now.toRadixString(16)}-$rand';
  }
}
