import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/entity/library_file.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/http/api_failure.dart';
import 'package:folio/offline/offline_downloader.dart';
import 'package:folio/offline/offline_item.dart';
import 'package:folio/offline/offline_progress.dart';
import 'package:folio/offline/offline_store.dart';
import 'package:folio/util/app_log.dart';

final offlineManagerProvider = NotifierProvider<OfflineManager, OfflineUiState>(
  OfflineManager.new,
);

class OfflineUiState {
  const OfflineUiState({this.items = const [], this.ready = false});

  final List<OfflineItem> items;
  final bool ready;

  OfflineItem? item(int fileId) {
    for (final row in items) {
      if (row.fileId == fileId) return row;
    }
    return null;
  }

  OfflineUiState copyWith({List<OfflineItem>? items, bool? ready}) {
    return OfflineUiState(items: items ?? this.items, ready: ready ?? this.ready);
  }
}

class OfflineEnqueue {
  const OfflineEnqueue({
    required this.file,
    required this.workId,
    required this.kind,
    required this.title,
    this.workTitle,
    this.subtitle,
    this.posterUrl,
    this.seasonNumber,
    this.episodeNumber,
  });

  final LibraryFileBrief file;
  final int workId;
  final String kind;
  final String title;
  final String? workTitle;
  final String? subtitle;
  final String? posterUrl;
  final int? seasonNumber;
  final int? episodeNumber;
}

/// 同时只跑一个下载。失败或暂停后从已写入字节继续。
class OfflineManager extends Notifier<OfflineUiState> {
  CancelToken? _token;
  int? _activeFileId;
  bool _pumping = false;
  bool _allowPump = true;
  DateTime _lastUi = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void>? _boot;

  @override
  OfflineUiState build() {
    _boot = _bootstrap();
    return const OfflineUiState();
  }

  Future<void> _bootstrap() async {
    try {
      final loaded = await OfflineStore.loadAll();
      final items = [
        for (final item in loaded)
          item.status == OfflineStatus.downloading
              ? item.copyWith(status: OfflineStatus.queued, updatedAt: DateTime.now().toUtc().toIso8601String())
              : item,
      ];
      for (final item in items) {
        if (item.status == OfflineStatus.queued) await OfflineStore.save(item);
      }
      if (!ref.mounted) return;
      state = OfflineUiState(items: _sort(items), ready: true);
      unawaited(flushOfflineProgress(ref.read(apiClientProvider)));
      unawaited(_pump());
    } catch (error) {
      appLog('offline', 'bootstrap fail $error');
      if (ref.mounted) state = const OfflineUiState(ready: true);
    }
  }

  Future<void> onSignedIn() async {
    _allowPump = true;
    await _boot;
    if (!ref.mounted) return;
    unawaited(flushOfflineProgress(ref.read(apiClientProvider)));
    unawaited(_pump());
  }

  Future<void> onAppResumed() async {
    if (!_allowPump) return;
    await _boot;
    if (!ref.mounted) return;
    unawaited(flushOfflineProgress(ref.read(apiClientProvider)));
    unawaited(_pump());
  }

  Future<void> onSignedOut() async {
    _allowPump = false;
    final active = _activeFileId;
    if (active != null) await pause(active);
  }

  Future<String> enqueue(OfflineEnqueue request) async {
    final existing = state.item(request.file.id) ?? await OfflineStore.load(request.file.id);
    if (existing != null) {
      if (existing.status == OfflineStatus.completed) {
        final video = await OfflineStore.completedVideo(existing.fileId);
        if (video != null) return 'offline.alreadyCompleted';
      }
      if (existing.status == OfflineStatus.downloading || existing.status == OfflineStatus.queued) {
        return 'offline.alreadyQueued';
      }
      if (existing.status == OfflineStatus.paused || existing.status == OfflineStatus.failed) {
        await resume(existing.fileId);
        return 'offline.started';
      }
    }
    final now = DateTime.now().toUtc().toIso8601String();
    final videoFile = OfflineStore.safeFileName(request.file.fileName);
    final item = OfflineItem(
      fileId: request.file.id,
      workId: request.workId,
      kind: request.kind,
      title: request.title.trim().isEmpty ? videoFile : request.title.trim(),
      workTitle: request.workTitle,
      subtitle: request.subtitle,
      fileName: request.file.fileName,
      videoFile: videoFile,
      sizeBytes: request.file.fileSize,
      downloadedBytes: 0,
      status: OfflineStatus.queued,
      posterUrl: request.posterUrl,
      seasonNumber: request.seasonNumber,
      episodeNumber: request.episodeNumber,
      durationMs: request.file.durationMs,
      createdAt: now,
      updatedAt: now,
    );
    final remaining = item.sizeBytes ?? 0;
    final dir = await OfflineStore.itemDir(item.fileId);
    if (remaining > 0 && !await OfflineStore.hasRoom(remainingBytes: remaining, path: dir.path)) {
      await OfflineStore.delete(item.fileId);
      return 'offline.noSpace';
    }
    await OfflineStore.save(item);
    _upsert(item);
    unawaited(_pump());
    return _activeFileId == item.fileId ? 'offline.started' : 'offline.started';
  }

  Future<void> pause(int fileId) async {
    if (_activeFileId == fileId) {
      _token?.cancel('pause');
    }
    final item = state.item(fileId) ?? await OfflineStore.load(fileId);
    if (item == null || item.status == OfflineStatus.completed) return;
    final next = item.copyWith(status: OfflineStatus.paused, updatedAt: DateTime.now().toUtc().toIso8601String());
    await OfflineStore.save(next);
    _upsert(next);
  }

  Future<void> resume(int fileId) async {
    final item = state.item(fileId) ?? await OfflineStore.load(fileId);
    if (item == null || item.status == OfflineStatus.completed) return;
    final next = item.copyWith(
      status: OfflineStatus.queued,
      error: null,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await OfflineStore.save(next);
    _upsert(next);
    unawaited(_pump());
  }

  Future<void> cancel(int fileId) async {
    if (_activeFileId == fileId) {
      _token?.cancel('cancel');
    }
    await OfflineStore.delete(fileId);
    state = state.copyWith(items: state.items.where((item) => item.fileId != fileId).toList());
    unawaited(_pump());
  }

  Future<void> remove(int fileId) => cancel(fileId);

  Future<void> _pump() async {
    if (_pumping || !_allowPump) return;
    _pumping = true;
    try {
      while (ref.mounted && _allowPump) {
        final next = _nextQueued();
        if (next == null) return;
        await _run(next);
      }
    } finally {
      _pumping = false;
    }
  }

  OfflineItem? _nextQueued() {
    for (final item in state.items) {
      if (item.status == OfflineStatus.queued) return item;
    }
    return null;
  }

  Future<void> _run(OfflineItem seed) async {
    final token = CancelToken();
    _token = token;
    _activeFileId = seed.fileId;
    var item = seed.copyWith(
      status: OfflineStatus.downloading,
      error: null,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await OfflineStore.save(item);
    _upsert(item);
    try {
      final downloader = OfflineDownloader(ref.read(apiClientProvider));
      await downloader.download(
        item,
        cancelToken: token,
        onProgress: (downloaded, total) {
          _onBytes(seed.fileId, downloaded, total);
        },
      );
      final done = await OfflineStore.load(seed.fileId);
      if (done != null) _upsert(done);
    } on OfflineDownloadCancelled {
      await _markPaused(seed.fileId);
    } on OfflineNoSpaceException {
      final failed = (await OfflineStore.load(seed.fileId) ?? item).copyWith(
        status: OfflineStatus.failed,
        error: 'offline.noSpace',
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );
      await OfflineStore.save(failed);
      _upsert(failed);
    } catch (error) {
      if (token.isCancelled ||
          (error is ApiFailure && error.isCancel) ||
          (error is DioException && CancelToken.isCancel(error))) {
        await _markPaused(seed.fileId);
        return;
      }
      final unauthorized = (error is ApiFailure && error.unauthorized) ||
          (error is DioException && error.response?.statusCode == 401);
      if (unauthorized) {
        _allowPump = false;
        await _markPaused(seed.fileId, asQueued: true);
        return;
      }
      appLog('offline', 'download file=${seed.fileId} fail $error');
      final message = error is ApiFailure ? error.message : 'offline.failed';
      final failed = (await OfflineStore.load(seed.fileId) ?? item).copyWith(
        status: OfflineStatus.failed,
        error: message,
        updatedAt: DateTime.now().toUtc().toIso8601String(),
      );
      await OfflineStore.save(failed);
      _upsert(failed);
    } finally {
      if (identical(_token, token)) _token = null;
      if (_activeFileId == seed.fileId) _activeFileId = null;
    }
  }

  Future<void> _markPaused(int fileId, {bool asQueued = false}) async {
    final current = await OfflineStore.load(fileId) ?? state.item(fileId);
    if (current == null || current.status == OfflineStatus.completed) return;
    if (current.status != OfflineStatus.downloading && current.status != OfflineStatus.queued) return;
    final next = current.copyWith(
      status: asQueued ? OfflineStatus.queued : OfflineStatus.paused,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await OfflineStore.save(next);
    _upsert(next);
  }

  void _onBytes(int fileId, int downloaded, int? total) {
    final now = DateTime.now();
    if (now.difference(_lastUi) < const Duration(milliseconds: 400)) return;
    _lastUi = now;
    final current = state.item(fileId);
    if (current == null) return;
    _upsert(current.copyWith(downloadedBytes: downloaded, sizeBytes: total ?? current.sizeBytes));
  }

  void _upsert(OfflineItem item) {
    final items = [...state.items];
    final index = items.indexWhere((row) => row.fileId == item.fileId);
    if (index >= 0) {
      items[index] = item;
    } else {
      items.insert(0, item);
    }
    state = state.copyWith(items: _sort(items));
  }

  List<OfflineItem> _sort(List<OfflineItem> items) {
    int rank(OfflineStatus status) => switch (status) {
          OfflineStatus.downloading => 0,
          OfflineStatus.queued => 1,
          OfflineStatus.paused => 2,
          OfflineStatus.failed => 3,
          OfflineStatus.completed => 4,
        };
    final next = [...items];
    next.sort((a, b) {
      final byStatus = rank(a.status).compareTo(rank(b.status));
      if (byStatus != 0) return byStatus;
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return next;
  }
}
