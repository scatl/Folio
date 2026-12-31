import 'dart:convert';
import 'dart:io';

import 'package:folio/offline/offline_item.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 应用私有目录 `offline/{fileId}/`：原文件、字幕、海报、`meta.json`。
abstract final class OfflineStore {
  static const _rootName = 'offline';
  static const _metaName = 'meta.json';
  static const _progressName = 'progress.json';
  static const extraFreeBytes = 64 * 1024 * 1024;

  static Future<Directory> rootDir() async {
    final support = await getApplicationSupportDirectory();
    final dir = Directory(p.join(support.path, _rootName));
    await dir.create(recursive: true);
    return dir;
  }

  static Future<Directory> itemDir(int fileId) async {
    final dir = Directory(p.join((await rootDir()).path, '$fileId'));
    await dir.create(recursive: true);
    return dir;
  }

  static Future<File> progressFile() async {
    return File(p.join((await rootDir()).path, _progressName));
  }

  static String safeFileName(String name) {
    var base = name.replaceAll('\\', '/').split('/').last.trim();
    base = base.replaceAll(RegExp(r'[<>:"|?*\x00-\x1f]'), '_');
    if (base.isEmpty || base == '.' || base == '..') return 'video';
    return base;
  }

  static File videoFile(Directory dir, OfflineItem item) {
    return File(p.join(dir.path, item.videoFile));
  }

  static File partFile(Directory dir, OfflineItem item) {
    return File(p.join(dir.path, '${item.videoFile}.part'));
  }

  static File? posterFile(Directory dir, OfflineItem item) {
    final name = item.posterFile;
    if (name == null || name.isEmpty) return null;
    return File(p.join(dir.path, name));
  }

  static File subtitleFile(Directory dir, OfflineSubtitle sub) {
    return File(p.join(dir.path, sub.file));
  }

  static Future<void> save(OfflineItem item) async {
    final dir = await itemDir(item.fileId);
    final dest = File(p.join(dir.path, _metaName));
    final tmp = File(p.join(dir.path, '$_metaName.tmp'));
    await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(item.toJson()), flush: true);
    if (await dest.exists()) await dest.delete();
    await tmp.rename(dest.path);
  }

  static Future<OfflineItem?> load(int fileId) async {
    final dir = Directory(p.join((await rootDir()).path, '$fileId'));
    final meta = File(p.join(dir.path, _metaName));
    if (!await meta.exists()) return null;
    try {
      final json = jsonDecode(await meta.readAsString());
      if (json is! Map) return null;
      return OfflineItem.fromJson(Map<String, dynamic>.from(json));
    } catch (_) {
      return null;
    }
  }

  static Future<List<OfflineItem>> loadAll() async {
    final root = await rootDir();
    final items = <OfflineItem>[];
    await for (final entity in root.list()) {
      if (entity is! Directory) continue;
      final meta = File(p.join(entity.path, _metaName));
      if (!await meta.exists()) continue;
      try {
        final json = jsonDecode(await meta.readAsString());
        if (json is! Map) continue;
        items.add(OfflineItem.fromJson(Map<String, dynamic>.from(json)));
      } catch (_) {}
    }
    items.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return items;
  }

  static Future<void> delete(int fileId) async {
    final dir = Directory(p.join((await rootDir()).path, '$fileId'));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  static Future<File?> completedVideo(int fileId) async {
    final item = await load(fileId);
    if (item == null || !item.isComplete) return null;
    final dir = Directory(p.join((await rootDir()).path, '$fileId'));
    final file = videoFile(dir, item);
    if (!await file.exists()) return null;
    final size = item.sizeBytes;
    if (size != null && size > 0 && await file.length() < size) return null;
    return file;
  }

  static Future<String?> posterPath(int fileId) async {
    final item = await load(fileId);
    if (item == null) return null;
    final dir = Directory(p.join((await rootDir()).path, '$fileId'));
    final file = posterFile(dir, item);
    if (file == null || !await file.exists()) return null;
    return file.path;
  }

  static Future<File?> subtitlePath(int fileId, String name) async {
    final item = await load(fileId);
    if (item == null) return null;
    final dir = Directory(p.join((await rootDir()).path, '$fileId'));
    for (final sub in item.subtitles) {
      if (sub.name == name) {
        final file = subtitleFile(dir, sub);
        if (await file.exists()) return file;
      }
    }
    return null;
  }

  static Future<int?> availableBytes(String path) async {
    try {
      final result = await Process.run('df', ['-k', path]);
      if (result.exitCode != 0) return null;
      final lines = result.stdout.toString().trim().split(RegExp(r'\r?\n'));
      if (lines.length < 2) return null;
      final parts = lines.last.trim().split(RegExp(r'\s+'));
      if (parts.length < 4) return null;
      final kb = int.tryParse(parts[3]);
      if (kb == null) return null;
      return kb * 1024;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> hasRoom({required int remainingBytes, required String path}) async {
    if (remainingBytes <= 0) return true;
    final free = await availableBytes(path);
    if (free == null) return true;
    return free >= remainingBytes + extraFreeBytes;
  }
}
