import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/image_source.dart';
import 'package:folio/widget/sheet/blur_modal_bottom_sheet.dart';
import 'package:gal/gal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:folio/i18n/folio_i18n.dart';

var _saving = false;
String? _album;

/// 长按详情里的素材图，先弹出底部菜单，确认后再把原图存进系统相册。
Future<void> saveArtworkToGallery(BuildContext context, String remoteUrl) async {
  if (_saving) return;
  final url = originalImageUrl(remoteUrl)?.trim();
  if (url == null || url.isEmpty) {
    _toast(context, folioTranslate('images.saveFailed'));
    return;
  }
  final confirmed = await showFolioSheet<bool>(
    context: context,
    maxHeightFactor: 0.32,
    builder: (sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: () => Navigator.pop(sheetContext, true),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                child: Row(
                  children: [
                    const Icon(Icons.download_outlined, size: 22, color: FolioColors.inkMuted),
                    const SizedBox(width: 12),
                    Text(
                      folioTranslate('images.saveToAlbum'),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: FolioColors.ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
  if (confirmed != true || !context.mounted || _saving) return;
  _saving = true;
  _toast(context, folioTranslate('images.saving'));
  try {
    final bytes = await _download(url);
    if (bytes.isEmpty) throw const FormatException('empty');
    await Gal.putImageBytes(bytes, name: _fileName(url), album: await _albumName());
    if (!context.mounted) return;
    _toast(context, folioTranslate('images.savedAlbum'));
  } on GalException catch (error) {
    if (!context.mounted) return;
    _toast(context, error.type == GalExceptionType.permissionDenied ? folioTranslate('images.noAlbumPermission') : folioTranslate('images.saveFailed'));
  } catch (_) {
    if (!context.mounted) return;
    _toast(context, folioTranslate('images.saveFailed'));
  } finally {
    _saving = false;
  }
}

Future<String> _albumName() async {
  final cached = _album;
  if (cached != null && cached.isNotEmpty) return cached;
  final name = (await PackageInfo.fromPlatform()).packageName.trim();
  if (name.isEmpty) throw StateError('empty package name');
  _album = name;
  return name;
}

Future<Uint8List> _download(String url) async {
  final dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 60),
      responseType: ResponseType.bytes,
      followRedirects: true,
    ),
  );
  try {
    final response = await dio.get<List<int>>(url);
    final data = response.data;
    if (data == null || data.isEmpty) return Uint8List(0);
    return Uint8List.fromList(data);
  } finally {
    dio.close();
  }
}

String _fileName(String url) {
  final path = Uri.tryParse(url)?.path ?? url;
  final file = path.split('/').last.split('?').first;
  final dot = file.lastIndexOf('.');
  final base = (dot > 0 ? file.substring(0, dot) : file).trim();
  final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '');
  if (cleaned.isEmpty) return 'folio';
  return cleaned.length > 80 ? cleaned.substring(0, 80) : cleaned;
}

void _toast(BuildContext context, String message) {
  if (!context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}
