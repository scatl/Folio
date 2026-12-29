import 'package:folio/api/entity/models.dart';

class DiskUsage {
  const DiskUsage({
    required this.path,
    required this.usedBytes,
    required this.totalBytes,
  });

  final String path;
  final int usedBytes;
  final int totalBytes;

  factory DiskUsage.fromJson(Map<String, dynamic> json) {
    return DiskUsage(
      path: json['path']?.toString() ?? '',
      usedBytes: asInt(json['usedBytes']),
      totalBytes: asInt(json['totalBytes']),
    );
  }
}

class FolderUsage {
  const FolderUsage({
    required this.id,
    required this.path,
    required this.usedBytes,
  });

  final String id;
  final String path;
  final int usedBytes;

  factory FolderUsage.fromJson(Map<String, dynamic> json) {
    return FolderUsage(
      id: json['id']?.toString() ?? '',
      path: json['path']?.toString() ?? '',
      usedBytes: asInt(json['usedBytes']),
    );
  }
}

class JvmResources {
  const JvmResources({
    required this.heapUsedBytes,
    required this.heapMaxBytes,
    required this.nonHeapUsedBytes,
    required this.directUsedBytes,
    required this.threadCount,
    required this.openFiles,
    required this.maxFiles,
    required this.gcCount,
    required this.gcTimeMs,
    required this.uptimeSeconds,
  });

  final int heapUsedBytes;
  final int heapMaxBytes;
  final int nonHeapUsedBytes;
  final int? directUsedBytes;
  final int threadCount;
  final int? openFiles;
  final int? maxFiles;
  final int gcCount;
  final int gcTimeMs;
  final int uptimeSeconds;

  factory JvmResources.fromJson(Map<String, dynamic> json) {
    return JvmResources(
      heapUsedBytes: asInt(json['heapUsedBytes']),
      heapMaxBytes: asInt(json['heapMaxBytes']),
      nonHeapUsedBytes: asInt(json['nonHeapUsedBytes']),
      directUsedBytes: asIntOrNull(json['directUsedBytes']),
      threadCount: asInt(json['threadCount']),
      openFiles: asIntOrNull(json['openFiles']),
      maxFiles: asIntOrNull(json['maxFiles']),
      gcCount: asInt(json['gcCount'] ?? 0),
      gcTimeMs: asInt(json['gcTimeMs'] ?? 0),
      uptimeSeconds: asInt(json['uptimeSeconds']),
    );
  }
}

class DatabaseResources {
  const DatabaseResources({
    required this.poolActive,
    required this.poolIdle,
    required this.poolMax,
    required this.threadsConnected,
  });

  final int? poolActive;
  final int? poolIdle;
  final int? poolMax;
  final int? threadsConnected;

  factory DatabaseResources.fromJson(Map<String, dynamic> json) {
    return DatabaseResources(
      poolActive: asIntOrNull(json['poolActive']),
      poolIdle: asIntOrNull(json['poolIdle']),
      poolMax: asIntOrNull(json['poolMax']),
      threadsConnected: asIntOrNull(json['threadsConnected']),
    );
  }
}

class TranscodeSession {
  const TranscodeSession({
    required this.id,
    required this.fileId,
    required this.fileName,
    required this.action,
    required this.hardware,
    required this.pid,
    required this.alive,
  });

  final String id;
  final int fileId;
  final String fileName;
  final String action;
  final String hardware;
  final int? pid;
  final bool alive;

  factory TranscodeSession.fromJson(Map<String, dynamic> json) {
    return TranscodeSession(
      id: json['id']?.toString() ?? '',
      fileId: asInt(json['fileId']),
      fileName: json['fileName']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      hardware: json['hardware']?.toString() ?? '',
      pid: asIntOrNull(json['pid']),
      alive: asBool(json['alive']),
    );
  }
}

class ActivityResources {
  const ActivityResources({
    required this.transcodeActive,
    required this.transcodeVideoActive,
    required this.transcodeVideoLimit,
    required this.scrapeRunning,
    required this.scrapeQueued,
    required this.scrapeConcurrency,
    required this.scanning,
    required this.scanningLibraries,
    required this.sessions,
  });

  final int transcodeActive;
  final int transcodeVideoActive;
  final int transcodeVideoLimit;
  final int scrapeRunning;
  final int scrapeQueued;
  final int scrapeConcurrency;
  final bool scanning;
  final List<String> scanningLibraries;
  final List<TranscodeSession> sessions;

  factory ActivityResources.fromJson(Map<String, dynamic> json) {
    return ActivityResources(
      transcodeActive: asInt(json['transcodeActive'] ?? 0),
      transcodeVideoActive: asInt(json['transcodeVideoActive'] ?? 0),
      transcodeVideoLimit: asInt(json['transcodeVideoLimit'] ?? 0),
      scrapeRunning: asInt(json['scrapeRunning'] ?? 0),
      scrapeQueued: asInt(json['scrapeQueued'] ?? 0),
      scrapeConcurrency: asInt(json['scrapeConcurrency'] ?? 0),
      scanning: asBool(json['scanning']),
      scanningLibraries: _stringList(json['scanningLibraries']),
      sessions: _resourceMaps(json['sessions']).map(TranscodeSession.fromJson).toList(),
    );
  }
}

class ProcessResources {
  const ProcessResources({
    required this.pid,
    required this.name,
    required this.role,
    required this.cpuPercent,
    required this.memoryBytes,
    required this.threads,
    required this.uptimeSeconds,
  });

  final int pid;
  final String name;
  final String role;
  final double? cpuPercent;
  final int? memoryBytes;
  final int? threads;
  final int? uptimeSeconds;

  factory ProcessResources.fromJson(Map<String, dynamic> json) {
    return ProcessResources(
      pid: asInt(json['pid']),
      name: json['name']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      cpuPercent: asDouble(json['cpuPercent']),
      memoryBytes: asIntOrNull(json['memoryBytes']),
      threads: asIntOrNull(json['threads']),
      uptimeSeconds: asIntOrNull(json['uptimeSeconds']),
    );
  }
}

class ServerResources {
  const ServerResources({
    required this.sampledAt,
    required this.scope,
    required this.cpuCount,
    required this.cpuPercent,
    required this.loadAverage,
    required this.memoryUsedBytes,
    required this.memoryTotalBytes,
    required this.disks,
    required this.diskReadBytesPerSec,
    required this.diskWriteBytesPerSec,
    required this.networkRxBytesPerSec,
    required this.networkTxBytesPerSec,
    required this.gpuAvailable,
    required this.gpuBusyPercent,
    required this.folders,
    required this.jvm,
    required this.database,
    required this.activity,
    required this.processes,
  });

  final String sampledAt;
  final String scope;
  final int cpuCount;
  final double? cpuPercent;
  final double? loadAverage;
  final int? memoryUsedBytes;
  final int? memoryTotalBytes;
  final List<DiskUsage> disks;
  final int? diskReadBytesPerSec;
  final int? diskWriteBytesPerSec;
  final int? networkRxBytesPerSec;
  final int? networkTxBytesPerSec;
  final bool gpuAvailable;
  final double? gpuBusyPercent;
  final List<FolderUsage> folders;
  final JvmResources jvm;
  final DatabaseResources database;
  final ActivityResources activity;
  final List<ProcessResources> processes;

  factory ServerResources.fromJson(Map<String, dynamic> json) {
    return ServerResources(
      sampledAt: json['sampledAt']?.toString() ?? '',
      scope: json['scope']?.toString() ?? 'host',
      cpuCount: asInt(json['cpuCount']),
      cpuPercent: asDouble(json['cpuPercent']),
      loadAverage: asDouble(json['loadAverage']),
      memoryUsedBytes: asIntOrNull(json['memoryUsedBytes']),
      memoryTotalBytes: asIntOrNull(json['memoryTotalBytes']),
      disks: _resourceMaps(json['disks']).map(DiskUsage.fromJson).toList(),
      diskReadBytesPerSec: asIntOrNull(json['diskReadBytesPerSec']),
      diskWriteBytesPerSec: asIntOrNull(json['diskWriteBytesPerSec']),
      networkRxBytesPerSec: asIntOrNull(json['networkRxBytesPerSec']),
      networkTxBytesPerSec: asIntOrNull(json['networkTxBytesPerSec']),
      gpuAvailable: asBool(json['gpuAvailable']),
      gpuBusyPercent: asDouble(json['gpuBusyPercent']),
      folders: _resourceMaps(json['folders']).map(FolderUsage.fromJson).toList(),
      jvm: JvmResources.fromJson(Map<String, dynamic>.from(json['jvm'] as Map? ?? const {})),
      database: DatabaseResources.fromJson(Map<String, dynamic>.from(json['database'] as Map? ?? const {})),
      activity: ActivityResources.fromJson(Map<String, dynamic>.from(json['activity'] as Map? ?? const {})),
      processes: _resourceMaps(json['processes']).map(ProcessResources.fromJson).toList(),
    );
  }
}

List<Map<String, dynamic>> _resourceMaps(dynamic value) {
  if (value is! List) return const [];
  return value.whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
}

List<String> _stringList(dynamic value) {
  if (value is! List) return const [];
  return value.map((item) => item?.toString().trim() ?? '').where((item) => item.isNotEmpty).toList();
}
