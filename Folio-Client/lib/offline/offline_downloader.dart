import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/http/api_failure.dart';
import 'package:folio/offline/offline_item.dart';
import 'package:folio/offline/offline_store.dart';
import 'package:folio/util/app_log.dart';
import 'package:folio/util/image_source.dart';
import 'package:path/path.dart' as p;

typedef OfflineProgressCallback = void Function(int downloaded, int? total);

class OfflineNoSpaceException implements Exception {}

class OfflineDownloadCancelled implements Exception {}

/// 用登录 Cookie 拉原文件，Range 断点续传；同时尽量带上外挂字幕和海报。
class OfflineDownloader {
  OfflineDownloader(this.api);

  final ApiClient api;

  Future<void> download(
    OfflineItem item, {
    required CancelToken cancelToken,
    required OfflineProgressCallback onProgress,
  }) async {
    final dir = await OfflineStore.itemDir(item.fileId);
    await _downloadPoster(item, dir, cancelToken);
    await _downloadSubtitles(item, dir, cancelToken);
    await _downloadVideo(item, dir, cancelToken, onProgress);
  }

  Future<void> _downloadPoster(OfflineItem item, Directory dir, CancelToken cancelToken) async {
    final url = originalImageUrl(item.posterUrl) ?? item.posterUrl;
    if (url == null || url.trim().isEmpty) return;
    try {
      final bytes = await _fetchBytes(url.trim(), cancelToken);
      if (bytes == null || bytes.isEmpty) return;
      final name = 'poster${_imageExt(url, bytes)}';
      final file = File(p.join(dir.path, name));
      await file.writeAsBytes(bytes, flush: true);
      final next = item.copyWith(posterFile: name, updatedAt: _now());
      await OfflineStore.save(next);
    } on OfflineDownloadCancelled {
      rethrow;
    } catch (error) {
      if (cancelToken.isCancelled) throw OfflineDownloadCancelled();
      appLog('offline', 'poster file=${item.fileId} fail $error');
    }
  }

  Future<void> _downloadSubtitles(OfflineItem item, Directory dir, CancelToken cancelToken) async {
    List<String> names;
    try {
      names = await api.get(
        ApiPath.libraryFiles.subtitles(item.fileId),
        cancelToken: cancelToken,
        parser: (data) {
          if (data is! List) return const <String>[];
          return data.map((row) => row.toString()).where((name) => name.trim().isNotEmpty).toList();
        },
      );
    } on OfflineDownloadCancelled {
      rethrow;
    } catch (error) {
      if (cancelToken.isCancelled) throw OfflineDownloadCancelled();
      appLog('offline', 'sub list file=${item.fileId} fail $error');
      return;
    }
    if (names.isEmpty) return;
    final subsDir = Directory(p.join(dir.path, 'subs'));
    await subsDir.create(recursive: true);
    final saved = <OfflineSubtitle>[];
    for (final name in names) {
      _throwIfCancelled(cancelToken);
      try {
        final bytes = await api.getBytes(
          ApiPath.libraryFiles.subtitleContent(item.fileId),
          queryParameters: {'name': name},
          cancelToken: cancelToken,
        );
        if (bytes.isEmpty) continue;
        final fileName = OfflineStore.safeFileName(name);
        final relative = p.join('subs', fileName);
        await File(p.join(dir.path, relative)).writeAsBytes(bytes, flush: true);
        saved.add(OfflineSubtitle(name: name, file: relative));
      } on OfflineDownloadCancelled {
        rethrow;
      } catch (error) {
        if (cancelToken.isCancelled) throw OfflineDownloadCancelled();
        appLog('offline', 'sub file=${item.fileId} name=$name fail $error');
      }
    }
    if (saved.isEmpty) return;
    final current = await OfflineStore.load(item.fileId) ?? item;
    await OfflineStore.save(current.copyWith(subtitles: saved, updatedAt: _now()));
  }

  Future<void> _downloadVideo(
    OfflineItem seed,
    Directory dir,
    CancelToken cancelToken,
    OfflineProgressCallback onProgress,
  ) async {
    var item = await OfflineStore.load(seed.fileId) ?? seed;
    final part = OfflineStore.partFile(dir, item);
    final dest = OfflineStore.videoFile(dir, item);
    if (await dest.exists() && item.sizeBytes != null && await dest.length() >= (item.sizeBytes ?? 0)) {
      await OfflineStore.save(item.copyWith(
        downloadedBytes: item.sizeBytes,
        status: OfflineStatus.completed,
        error: null,
        updatedAt: _now(),
      ));
      return;
    }
    var offset = await part.exists() ? await part.length() : 0;
    if (offset > 0 && item.sizeBytes != null && offset > item.sizeBytes!) {
      await part.delete();
      offset = 0;
    }
    final remaining = (item.sizeBytes ?? 0) - offset;
    if (item.sizeBytes != null && item.sizeBytes! > 0) {
      final room = await OfflineStore.hasRoom(remainingBytes: remaining < 0 ? 0 : remaining, path: dir.path);
      if (!room) throw OfflineNoSpaceException();
    }

    final connection = api.baseUrl;
    if (connection == null || connection.isEmpty) {
      throw const ApiFailure(message: 'common.noServerUrl');
    }
    final url = ApiClient.resolveUrl(ServerConnection.parse(connection), ApiPath.libraryFiles.content(item.fileId));
    final response = await api.dio.get<ResponseBody>(
      url,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.stream,
        followRedirects: true,
        receiveTimeout: const Duration(hours: 6),
        sendTimeout: const Duration(minutes: 1),
        headers: {
          HttpHeaders.acceptHeader: '*/*',
          if (offset > 0) HttpHeaders.rangeHeader: 'bytes=$offset-',
        },
        validateStatus: (code) => code == 200 || code == 206,
      ),
    );
    _throwIfCancelled(cancelToken);
    final status = response.statusCode ?? 0;
    if (status == 200 && offset > 0) {
      if (await part.exists()) await part.delete();
      offset = 0;
    }
    final total = _totalSize(response, offset) ?? item.sizeBytes;
    if (total != null && total > 0) {
      final room = await OfflineStore.hasRoom(remainingBytes: total - offset, path: dir.path);
      if (!room) throw OfflineNoSpaceException();
    }

    final raf = await part.open(mode: offset > 0 ? FileMode.append : FileMode.write);
    var downloaded = offset;
    var lastSaved = downloaded;
    try {
      final stream = response.data?.stream;
      if (stream == null) throw const ApiFailure(message: 'error.emptyResponse');
      await for (final chunk in stream) {
        _throwIfCancelled(cancelToken);
        await raf.writeFrom(chunk);
        downloaded += chunk.length;
        onProgress(downloaded, total);
        if (downloaded - lastSaved >= 2 * 1024 * 1024) {
          await raf.flush();
          lastSaved = downloaded;
          item = (await OfflineStore.load(item.fileId) ?? item).copyWith(
            downloadedBytes: downloaded,
            sizeBytes: total,
            status: OfflineStatus.downloading,
            updatedAt: _now(),
          );
          await OfflineStore.save(item);
        }
      }
      await raf.flush();
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) throw OfflineDownloadCancelled();
      rethrow;
    } finally {
      await raf.close();
    }
    _throwIfCancelled(cancelToken);
    if (total != null && total > 0 && downloaded < total) {
      throw const ApiFailure(message: 'error.emptyResponse');
    }
    if (await dest.exists()) await dest.delete();
    await part.rename(dest.path);
    await OfflineStore.save((await OfflineStore.load(item.fileId) ?? item).copyWith(
      downloadedBytes: downloaded,
      sizeBytes: total ?? downloaded,
      status: OfflineStatus.completed,
      error: null,
      updatedAt: _now(),
    ));
    onProgress(downloaded, total ?? downloaded);
  }

  int? _totalSize(Response<ResponseBody> response, int offset) {
    final range = response.headers.value(HttpHeaders.contentRangeHeader);
    if (range != null) {
      final slash = range.lastIndexOf('/');
      if (slash >= 0) {
        final total = int.tryParse(range.substring(slash + 1).trim());
        if (total != null && total > 0) return total;
      }
    }
    final length = response.headers.value(HttpHeaders.contentLengthHeader);
    final n = int.tryParse(length ?? '');
    if (n == null || n <= 0) return null;
    return offset + n;
  }

  Future<Uint8List?> _fetchBytes(String url, CancelToken cancelToken) async {
    if (url.startsWith('/')) {
      return api.getBytes(url, cancelToken: cancelToken);
    }
    if (!url.startsWith('http://') && !url.startsWith('https://')) return null;
    final response = await api.dio.get<List<int>>(
      url,
      cancelToken: cancelToken,
      options: Options(
        responseType: ResponseType.bytes,
        receiveTimeout: const Duration(minutes: 2),
        followRedirects: true,
        validateStatus: (code) => code != null && code >= 200 && code < 400,
      ),
    );
    final data = response.data;
    if (data == null || data.isEmpty) return null;
    return Uint8List.fromList(data);
  }

  String _imageExt(String url, Uint8List bytes) {
    final path = url.split('?').first.toLowerCase();
    if (path.endsWith('.png')) return '.png';
    if (path.endsWith('.webp')) return '.webp';
    if (path.endsWith('.gif')) return '.gif';
    if (bytes.length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50) return '.png';
    if (bytes.length >= 12 && bytes[8] == 0x57 && bytes[9] == 0x45) return '.webp';
    return '.jpg';
  }

  void _throwIfCancelled(CancelToken token) {
    if (token.isCancelled) throw OfflineDownloadCancelled();
  }

  String _now() => DateTime.now().toUtc().toIso8601String();
}
