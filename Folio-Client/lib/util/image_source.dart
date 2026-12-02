import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ImageSourceMode { official, custom }

enum ImageSizeKind { poster, backdrop, still, profile, logo }

/// 官方直连用复数域名；国内对 image.tmdb.org 常不通。
const officialImageBase = 'https://images.tmdb.org/t/p/original';
const defaultCustomImageBase = officialImageBase;

const defaultImageSizes = <ImageSizeKind, String>{
  ImageSizeKind.poster: 'w500',
  ImageSizeKind.backdrop: 'w780',
  ImageSizeKind.still: 'w300',
  ImageSizeKind.profile: 'w185',
  ImageSizeKind.logo: 'original',
};

const _modeKey = 'folio.imageSource';
const _customKey = 'folio.imageCustomBase';
const _sizeKey = 'folio.imageSizes';

/// Notifies listeners when image source / size preference changes.
final imageSourceListenable = ValueNotifier<int>(0);

ImageSourceMode _mode = ImageSourceMode.official;
String _customBase = defaultCustomImageBase;
final Map<ImageSizeKind, String> _sizes = Map<ImageSizeKind, String>.from(defaultImageSizes);
var _loaded = false;

ImageSourceMode get imageSourceMode => _mode;

String get imageCustomBase => _customBase;

Map<ImageSizeKind, String> get localImageSizes => Map.unmodifiable(_sizes);

String imageSizeValue(ImageSizeKind kind) => _sizes[kind] ?? defaultImageSizes[kind]!;

Future<void> loadImageSourcePreference() async {
  if (_loaded) return;
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_modeKey);
  // 旧版曾有 wsrv，统一回落到官方
  _mode = switch (raw) {
    'custom' => ImageSourceMode.custom,
    _ => ImageSourceMode.official,
  };
  _customBase = prefs.getString(_customKey)?.trim().isNotEmpty == true
      ? prefs.getString(_customKey)!.trim()
      : defaultCustomImageBase;
  final sizeRaw = prefs.getString(_sizeKey);
  if (sizeRaw != null && sizeRaw.isNotEmpty) {
    try {
      final parsed = jsonDecode(sizeRaw);
      if (parsed is Map) {
        for (final kind in ImageSizeKind.values) {
          final next = parsed[kind.name]?.toString().trim();
          if (next != null && next.isNotEmpty) _sizes[kind] = next;
        }
      }
    } catch (_) {
      // ignore corrupt local data
    }
  }
  _loaded = true;
}

Future<void> setImageSourcePreference({
  required ImageSourceMode mode,
  String? customBase,
}) async {
  final prefs = await SharedPreferences.getInstance();
  _mode = mode;
  await prefs.setString(_modeKey, mode.name);
  if (customBase != null) {
    _customBase = customBase.trim().isEmpty ? defaultCustomImageBase : customBase.trim();
    await prefs.setString(_customKey, _customBase);
  }
  imageSourceListenable.value++;
}

Future<void> setImageSizePreference(ImageSizeKind kind, String size) async {
  final next = size.trim();
  if (next.isEmpty) return;
  _sizes[kind] = next;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    _sizeKey,
    jsonEncode({for (final entry in _sizes.entries) entry.key.name: entry.value}),
  );
  imageSourceListenable.value++;
}

ImageSizeKind sizeKindFromArtwork(String? kind) {
  switch ((kind ?? '').toLowerCase()) {
    case 'backdrop':
    case 'collection_backdrop':
      return ImageSizeKind.backdrop;
    case 'still':
      return ImageSizeKind.still;
    case 'logo':
      return ImageSizeKind.logo;
    case 'profile':
      return ImageSizeKind.profile;
    default:
      return ImageSizeKind.poster;
  }
}

({String size, String file})? parseTmdbPath(String url) {
  const marker = '/t/p/';
  final idx = url.indexOf(marker);
  if (idx < 0) return null;
  final after = url.substring(idx + marker.length).split('?').first.split('&').first;
  final slash = after.indexOf('/');
  if (slash < 0) return null;
  final size = after.substring(0, slash);
  final file = after.substring(slash + 1);
  if (size.isEmpty || file.isEmpty || file.contains('/')) return null;
  return (size: size, file: file);
}

String _baseWithSize(String base, String size) {
  var next = base.trim();
  while (next.endsWith('/')) {
    next = next.substring(0, next.length - 1);
  }
  const marker = '/t/p/';
  final idx = next.lastIndexOf(marker);
  if (idx < 0) return next;
  return '${next.substring(0, idx + marker.length)}$size';
}

/// Rewrite API TMDB CDN URLs for display (client-side direct).
/// [kind] 决定套用哪档本地尺寸；缺省按海报。
String? displayImageUrl(String? url, {ImageSizeKind kind = ImageSizeKind.poster}) {
  if (url == null) return null;
  final trimmed = url.trim();
  if (trimmed.isEmpty) return url;
  final parsed = parseTmdbPath(trimmed);
  if (parsed == null) return trimmed;

  final size = imageSizeValue(kind);
  switch (_mode) {
    case ImageSourceMode.custom:
      return '${_baseWithSize(_customBase, size)}/${parsed.file}';
    case ImageSourceMode.official:
      return '${_baseWithSize(officialImageBase, size)}/${parsed.file}';
  }
}
