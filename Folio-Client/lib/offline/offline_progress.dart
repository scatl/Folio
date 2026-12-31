import 'dart:convert';
import 'dart:io';

import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/http/api_failure.dart';
import 'package:folio/offline/offline_store.dart';
import 'package:folio/util/app_log.dart';

class OfflineWatchProgress {
  const OfflineWatchProgress({
    required this.fileId,
    required this.positionMs,
    this.durationMs,
    required this.pending,
    required this.updatedAt,
  });

  final int fileId;
  final int positionMs;
  final int? durationMs;
  final bool pending;
  final String updatedAt;

  Map<String, dynamic> toJson() => {
        'fileId': fileId,
        'positionMs': positionMs,
        'durationMs': durationMs,
        'pending': pending,
        'updatedAt': updatedAt,
      };

  factory OfflineWatchProgress.fromJson(Map<String, dynamic> json) {
    return OfflineWatchProgress(
      fileId: int.tryParse('${json['fileId']}') ?? 0,
      positionMs: int.tryParse('${json['positionMs']}') ?? 0,
      durationMs: int.tryParse('${json['durationMs'] ?? ''}'),
      pending: json['pending'] == true,
      updatedAt: json['updatedAt']?.toString() ?? '',
    );
  }
}

abstract final class OfflineProgressStore {
  static Future<Map<int, OfflineWatchProgress>> _readAll() async {
    final file = await OfflineStore.progressFile();
    if (!await file.exists()) return {};
    try {
      final json = jsonDecode(await file.readAsString());
      if (json is! Map) return {};
      final out = <int, OfflineWatchProgress>{};
      json.forEach((key, value) {
        if (value is! Map) return;
        final row = OfflineWatchProgress.fromJson(Map<String, dynamic>.from(value));
        if (row.fileId > 0) out[row.fileId] = row;
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  static Future<void> _writeAll(Map<int, OfflineWatchProgress> rows) async {
    final file = await OfflineStore.progressFile();
    final encoded = <String, dynamic>{
      for (final entry in rows.entries) '${entry.key}': entry.value.toJson(),
    };
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(encoded), flush: true);
    if (await file.exists()) await file.delete();
    await tmp.rename(file.path);
  }

  static Future<OfflineWatchProgress?> get(int fileId) async {
    final rows = await _readAll();
    return rows[fileId];
  }

  static Future<void> save({
    required int fileId,
    required int positionMs,
    int? durationMs,
    required bool pending,
  }) async {
    final rows = await _readAll();
    rows[fileId] = OfflineWatchProgress(
      fileId: fileId,
      positionMs: positionMs,
      durationMs: durationMs,
      pending: pending,
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await _writeAll(rows);
  }

  static Future<void> markSynced(int fileId) async {
    final rows = await _readAll();
    final current = rows[fileId];
    if (current == null || !current.pending) return;
    rows[fileId] = OfflineWatchProgress(
      fileId: current.fileId,
      positionMs: current.positionMs,
      durationMs: current.durationMs,
      pending: false,
      updatedAt: current.updatedAt,
    );
    await _writeAll(rows);
  }

  static Future<List<OfflineWatchProgress>> pending() async {
    final rows = await _readAll();
    return rows.values.where((row) => row.pending).toList();
  }
}

/// 本地未同步进度优先；能连上服务器时用服务端进度。
Future<int?> resolveResumePositionMs(ApiClient api, int fileId) async {
  final local = await OfflineProgressStore.get(fileId);
  if (local != null && local.pending && local.positionMs > 0) {
    return local.positionMs;
  }
  try {
    final remote = await api.get(
      ApiPath.playback.progress,
      queryParameters: {'libraryFileId': fileId},
      parser: jsonParser(PlaybackProgress.fromJson),
    );
    return remote.resumePositionMs ?? (local != null && local.positionMs > 0 ? local.positionMs : null);
  } catch (_) {
    return local != null && local.positionMs > 0 ? local.positionMs : null;
  }
}

Future<void> reportWatchProgress(
  ApiClient api, {
  required int fileId,
  required int positionMs,
  int? durationMs,
}) async {
  await OfflineProgressStore.save(
    fileId: fileId,
    positionMs: positionMs,
    durationMs: durationMs,
    pending: true,
  );
  try {
    await api.put(
      ApiPath.playback.progress,
      data: {
        'libraryFileId': fileId,
        'positionMs': positionMs,
        if (durationMs != null && durationMs > 0) 'durationMs': durationMs,
      },
    );
    await OfflineProgressStore.markSynced(fileId);
  } catch (_) {}
}

Future<void> flushOfflineProgress(ApiClient api) async {
  final pending = await OfflineProgressStore.pending();
  for (final row in pending) {
    try {
      await api.put(
        ApiPath.playback.progress,
        data: {
          'libraryFileId': row.fileId,
          'positionMs': row.positionMs,
          if (row.durationMs != null && row.durationMs! > 0) 'durationMs': row.durationMs,
        },
      );
      await OfflineProgressStore.markSynced(row.fileId);
    } catch (error) {
      appLog('offline', 'progress sync file=${row.fileId} fail $error');
      return;
    }
  }
}
