import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/i18n/keys.generated.dart';
import 'package:folio/resources/resource_models.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class ResourcesPage extends ConsumerStatefulWidget {
  const ResourcesPage({super.key});

  @override
  ConsumerState<ResourcesPage> createState() => _ResourcesPageState();
}

class _ResourcesPageState extends ConsumerState<ResourcesPage> {
  Timer? _timer;
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  ServerResources? _snapshot;
  bool _inflight = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _load(silent: false));
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load({required bool silent}) async {
    if (_inflight) return;
    _inflight = true;
    if (mounted) {
      setState(() {
        if (silent) {
          _refreshing = true;
        } else {
          _loading = true;
        }
      });
    }
    try {
      final snapshot = await ref.read(apiClientProvider).get(
            ApiPath.server.resources,
            parser: jsonParser(ServerResources.fromJson),
          );
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _error = null;
      });
    } on ApiFailure catch (error) {
      if (!mounted) return;
      if (_snapshot == null) {
        setState(() => _error = folioLocalizeMessage(error.message));
      }
    } finally {
      _inflight = false;
      if (mounted) {
        setState(() {
          _loading = false;
          _refreshing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(folioI18nProvider);
    final snapshot = _snapshot;
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
                child: Row(
                  children: [
                    IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                    Expanded(
                      child: Text(
                        folioT(context, I18nKeys.resourcesTitle),
                        style: folioDisplay(size: 22, weight: FontWeight.w400),
                      ),
                    ),
                    IconButton(
                      tooltip: folioT(context, I18nKeys.commonRefresh),
                      onPressed: _loading || _refreshing ? null : () => _load(silent: true),
                      icon: FolioRefreshIcon(spinning: _refreshing),
                    ),
                  ],
                ),
              ),
              Expanded(child: _body(snapshot)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(ServerResources? snapshot) {
    if (_loading && snapshot == null) {
      return FolioLoading(label: folioT(context, I18nKeys.commonLoading));
    }
    if (_error != null && snapshot == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, style: const TextStyle(color: FolioColors.danger)),
        ),
      );
    }
    if (snapshot == null) return const SizedBox.shrink();
    final scope = snapshot.scope == 'container'
        ? folioT(context, I18nKeys.resourcesScopeContainer)
        : folioT(context, I18nKeys.resourcesScopeHost);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text(
          folioT(context, I18nKeys.resourcesLede),
          style: const TextStyle(color: FolioColors.inkMuted, height: 1.5),
        ),
        const SizedBox(height: 8),
        Text(
          '$scope · ${folioT(context, I18nKeys.resourcesCores, {'n': snapshot.cpuCount})}',
          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12),
        ),
        const SizedBox(height: 16),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _Gauge(
                  label: folioT(context, I18nKeys.resourcesCpu),
                  value: _percent(snapshot.cpuPercent),
                  detail: '${folioT(context, I18nKeys.resourcesLoad)} ${snapshot.loadAverage?.toStringAsFixed(2) ?? folioT(context, I18nKeys.resourcesUnavailable)}',
                  ratio: (snapshot.cpuPercent ?? 0) / 100,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Gauge(
                  label: folioT(context, I18nKeys.resourcesMemory),
                  value: _percent(_ratio(snapshot.memoryUsedBytes, snapshot.memoryTotalBytes) * 100),
                  detail: _usedOf(snapshot.memoryUsedBytes, snapshot.memoryTotalBytes),
                  ratio: _ratio(snapshot.memoryUsedBytes, snapshot.memoryTotalBytes),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Gauge(
                  label: folioT(context, I18nKeys.resourcesGpu),
                  value: snapshot.gpuAvailable ? _percent(snapshot.gpuBusyPercent) : folioT(context, I18nKeys.resourcesUnavailable),
                  detail: _gpu(snapshot),
                  ratio: (snapshot.gpuBusyPercent ?? 0) / 100,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = (constraints.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(width: width, child: _Chip(label: folioT(context, I18nKeys.resourcesDiskRead), value: _rate(snapshot.diskReadBytesPerSec))),
                SizedBox(width: width, child: _Chip(label: folioT(context, I18nKeys.resourcesDiskWrite), value: _rate(snapshot.diskWriteBytesPerSec))),
                SizedBox(width: width, child: _Chip(label: folioT(context, I18nKeys.resourcesNetworkRx), value: _rate(snapshot.networkRxBytesPerSec))),
                SizedBox(width: width, child: _Chip(label: folioT(context, I18nKeys.resourcesNetworkTx), value: _rate(snapshot.networkTxBytesPerSec))),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        _Section(
          title: folioT(context, I18nKeys.resourcesDisk),
          child: Column(
            children: [
              for (var i = 0; i < snapshot.disks.length; i++) ...[
                if (i > 0) const Divider(height: 22, color: FolioColors.line),
                _DiskBlock(
                  path: snapshot.disks[i].path,
                  used: _usedOf(snapshot.disks[i].usedBytes, snapshot.disks[i].totalBytes),
                  percent: _percent(_ratio(snapshot.disks[i].usedBytes, snapshot.disks[i].totalBytes) * 100),
                  ratio: _ratio(snapshot.disks[i].usedBytes, snapshot.disks[i].totalBytes),
                  folders: [
                    for (final folder in _foldersOnDisk(snapshot, snapshot.disks[i].path))
                      (label: _folder(folder.id), value: _bytes(folder.usedBytes)),
                  ],
                ),
              ],
              if (_orphanFolders(snapshot).isNotEmpty) ...[
                if (snapshot.disks.isNotEmpty) const Divider(height: 22, color: FolioColors.line),
                _DiskBlock(
                  folders: [
                    for (final folder in _orphanFolders(snapshot))
                      (label: _folder(folder.id), value: _bytes(folder.usedBytes)),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Section(
          title: folioT(context, I18nKeys.resourcesActivity),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _MetricRow(
                label: folioT(context, I18nKeys.resourcesTranscode),
                value: folioT(context, I18nKeys.resourcesTranscodeSlots, {
                  'active': snapshot.activity.transcodeVideoActive,
                  'limit': snapshot.activity.transcodeVideoLimit,
                }),
              ),
              const Divider(height: 1, color: FolioColors.line),
              _MetricRow(
                label: folioT(context, I18nKeys.resourcesScrape),
                value:
                    '${folioT(context, I18nKeys.resourcesScrapeSlots, {'active': snapshot.activity.scrapeRunning, 'limit': snapshot.activity.scrapeConcurrency})} · ${folioT(context, I18nKeys.resourcesScrapeQueued, {'n': snapshot.activity.scrapeQueued})}',
              ),
              const Divider(height: 1, color: FolioColors.line),
              _MetricRow(
                label: folioT(context, I18nKeys.resourcesScan),
                value: _scan(snapshot),
                live: snapshot.activity.scanning,
              ),
              const Divider(height: 1, color: FolioColors.line),
              _MetricRow(
                label: folioT(context, I18nKeys.resourcesSessions),
                value: snapshot.activity.sessions.isEmpty
                    ? folioT(context, I18nKeys.resourcesEmptySessions)
                    : '${snapshot.activity.sessions.length}',
                live: snapshot.activity.sessions.isNotEmpty,
              ),
              if (snapshot.activity.sessions.isNotEmpty) ...[
                const SizedBox(height: 8),
                for (final session in snapshot.activity.sessions) _SessionCard(session: session),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Section(
          title: folioT(context, I18nKeys.resourcesJvm),
          child: Column(
            children: [
              _Meter(
                label: folioT(context, I18nKeys.resourcesHeap),
                value: _usedOf(snapshot.jvm.heapUsedBytes, snapshot.jvm.heapMaxBytes),
                ratio: _ratio(snapshot.jvm.heapUsedBytes, snapshot.jvm.heapMaxBytes),
              ),
              const SizedBox(height: 12),
              _FactGrid(
                items: [
                  (label: folioT(context, I18nKeys.resourcesNonHeap), value: _bytes(snapshot.jvm.nonHeapUsedBytes)),
                  (label: folioT(context, I18nKeys.resourcesDirectMemory), value: _bytes(snapshot.jvm.directUsedBytes)),
                  (label: folioT(context, I18nKeys.resourcesThreads), value: '${snapshot.jvm.threadCount}'),
                  (
                    label: folioT(context, I18nKeys.resourcesOpenFiles),
                    value: snapshot.jvm.openFiles?.toString() ?? folioT(context, I18nKeys.resourcesUnavailable),
                  ),
                  (
                    label: folioT(context, I18nKeys.resourcesGc),
                    value: folioT(context, I18nKeys.resourcesGcValue, {
                      'count': snapshot.jvm.gcCount,
                      'time': folioT(context, I18nKeys.resourcesMilliseconds, {'n': snapshot.jvm.gcTimeMs}),
                    }),
                  ),
                  (label: folioT(context, I18nKeys.resourcesDbPool), value: _pool(snapshot)),
                  (
                    label: folioT(context, I18nKeys.resourcesDbThreads),
                    value: snapshot.database.threadsConnected?.toString() ?? folioT(context, I18nKeys.resourcesUnavailable),
                  ),
                  (label: folioT(context, I18nKeys.resourcesUptime), value: _uptime(snapshot.jvm.uptimeSeconds)),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _Section(
          title: folioT(context, I18nKeys.resourcesProcesses),
          child: snapshot.processes.isEmpty
              ? Text(folioT(context, I18nKeys.resourcesEmptyProcesses), style: const TextStyle(color: FolioColors.inkFaint))
              : Column(
                  children: [
                    for (var i = 0; i < snapshot.processes.length; i++) ...[
                      if (i > 0) const Divider(height: 22, color: FolioColors.line),
                      _ProcessCard(process: snapshot.processes[i]),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  String _percent(double? value) {
    if (value == null) return folioT(context, I18nKeys.resourcesUnavailable);
    return folioT(context, I18nKeys.resourcesPercent, {'n': value.toStringAsFixed(1)});
  }

  String _bytes(int? size) {
    if (size == null || size < 0) return folioT(context, I18nKeys.resourcesUnavailable);
    if (size >= 1024 * 1024 * 1024) return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
    if (size >= 1024 * 1024) return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
    if (size >= 1024) return '${(size / 1024).round()} KB';
    return '$size B';
  }

  String _usedOf(int? used, int? total) {
    if (used == null || total == null || total <= 0) return folioT(context, I18nKeys.resourcesUnavailable);
    return folioT(context, I18nKeys.resourcesUsedOf, {'used': _bytes(used), 'total': _bytes(total)});
  }

  double _ratio(int? used, int? total) {
    if (used == null || total == null || total <= 0) return 0;
    return (used / total).clamp(0, 1);
  }

  String _uptime(int? seconds) {
    if (seconds == null || seconds < 0) return folioT(context, I18nKeys.resourcesUnavailable);
    if (seconds < 60) return folioT(context, I18nKeys.resourcesSeconds, {'n': seconds});
    if (seconds < 3600) return folioT(context, I18nKeys.resourcesMinutes, {'n': (seconds / 60).round()});
    if (seconds < 86400) return folioT(context, I18nKeys.resourcesHours, {'n': (seconds / 3600).toStringAsFixed(1)});
    return folioT(context, I18nKeys.resourcesDays, {'n': (seconds / 86400).toStringAsFixed(1)});
  }

  String _rate(int? value) {
    if (value == null) return folioT(context, I18nKeys.resourcesUnavailable);
    return folioT(context, I18nKeys.resourcesRate, {'n': _bytes(value)});
  }

  String _gpu(ServerResources snapshot) {
    if (!snapshot.gpuAvailable) return folioT(context, I18nKeys.resourcesGpuMissing);
    return _percent(snapshot.gpuBusyPercent);
  }

  String _scan(ServerResources snapshot) {
    if (!snapshot.activity.scanning) return folioT(context, I18nKeys.resourcesScanIdle);
    return folioT(context, I18nKeys.resourcesScanRunning, {'names': snapshot.activity.scanningLibraries.join(', ')});
  }

  String _folder(String id) {
    return switch (id) {
      'transcode' => folioT(context, I18nKeys.resourcesFolderTranscode),
      'mysql' => folioT(context, I18nKeys.resourcesFolderMysql),
      'logs' => folioT(context, I18nKeys.resourcesFolderLogs),
      _ => id,
    };
  }

  String _normalizePath(String path) {
    return path.replaceAll('\\', '/').replaceAll(RegExp(r'/+$'), '').toLowerCase();
  }

  DiskUsage? _diskForFolder(String folderPath, List<DiskUsage> disks) {
    final folder = _normalizePath(folderPath);
    final ordered = [...disks]..sort((a, b) => _normalizePath(b.path).length.compareTo(_normalizePath(a.path).length));
    for (final disk in ordered) {
      final root = _normalizePath(disk.path);
      if (folder == root || folder.startsWith('$root/')) return disk;
    }
    return null;
  }

  List<FolderUsage> _foldersOnDisk(ServerResources snapshot, String diskPath) {
    return snapshot.folders.where((folder) => _diskForFolder(folder.path, snapshot.disks)?.path == diskPath).toList();
  }

  List<FolderUsage> _orphanFolders(ServerResources snapshot) {
    return snapshot.folders.where((folder) => _diskForFolder(folder.path, snapshot.disks) == null).toList();
  }

  String _pool(ServerResources snapshot) {
    final db = snapshot.database;
    if (db.poolActive == null || db.poolIdle == null || db.poolMax == null) {
      return folioT(context, I18nKeys.resourcesUnavailable);
    }
    return folioT(context, I18nKeys.resourcesDbPoolValue, {
      'active': db.poolActive,
      'idle': db.poolIdle,
      'max': db.poolMax,
    });
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return _Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: folioDisplay(size: 18, weight: FontWeight.w400)),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _Gauge extends StatelessWidget {
  const _Gauge({
    required this.label,
    required this.value,
    required this.detail,
    required this.ratio,
  });

  final String label;
  final String value;
  final String detail;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final color = ratio >= 0.85
        ? FolioColors.danger
        : ratio >= 0.65
            ? FolioColors.copper
            : FolioColors.teal;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      decoration: BoxDecoration(
        color: const Color(0xB812151C),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FolioColors.line),
      ),
      child: Column(
        children: [
          SizedBox(
            width: 58,
            height: 58,
            child: CustomPaint(
              painter: _RingPainter(ratio: ratio.clamp(0, 1), color: color),
              child: Center(
                child: Text(
                  value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, fontFeatures: [FontFeature.tabularFigures()]),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
          const SizedBox(height: 4),
          Text(
            detail,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: FolioColors.inkFaint, fontSize: 10, height: 1.3),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({required this.ratio, required this.color});

  final double ratio;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 5;
    final track = Paint()
      ..color = const Color(0x14FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final value = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * ratio,
      false,
      value,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) {
    return oldDelegate.ratio != ratio || oldDelegate.color != color;
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xB812151C),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FolioColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 11)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()])),
        ],
      ),
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.label, required this.value, this.live = false});

  final String label;
  final String value;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(color: live ? FolioColors.copper : FolioColors.inkMuted),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]),
            ),
          ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xB812151C),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FolioColors.line),
      ),
      child: child,
    );
  }
}

class _DiskBlock extends StatelessWidget {
  const _DiskBlock({
    this.path,
    this.used,
    this.percent,
    this.ratio,
    required this.folders,
  });

  final String? path;
  final String? used;
  final String? percent;
  final double? ratio;
  final List<({String label, String value})> folders;

  @override
  Widget build(BuildContext context) {
    final value = ratio ?? 0;
    final color = value >= 0.85
        ? FolioColors.danger
        : value >= 0.65
            ? FolioColors.copper
            : FolioColors.teal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (path != null && used != null) ...[
          Row(
            children: [
              Expanded(
                child: Text(
                  path!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: FolioColors.inkMuted),
                ),
              ),
              if (percent != null)
                Text(
                  percent!,
                  style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12, fontFeatures: [FontFeature.tabularFigures()]),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(used!, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: value.clamp(0, 1),
              minHeight: 7,
              backgroundColor: const Color(0x1AFFFFFF),
              color: color,
            ),
          ),
        ],
        if (folders.isNotEmpty) ...[
          if (path != null) const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: const Color(0x0AFFFFFF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                for (var i = 0; i < folders.length; i++) ...[
                  if (i > 0) const Divider(height: 1, color: Color(0x14FFFFFF)),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            folders[i].label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13),
                          ),
                        ),
                        Text(folders[i].value, style: const TextStyle(fontSize: 13, fontFeatures: [FontFeature.tabularFigures()])),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.label, required this.value, required this.ratio});

  final String label;
  final String value;
  final double ratio;

  @override
  Widget build(BuildContext context) {
    final color = ratio >= 0.85
        ? FolioColors.danger
        : ratio >= 0.65
            ? FolioColors.copper
            : FolioColors.teal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: const TextStyle(color: FolioColors.inkMuted))),
            Text(value, style: const TextStyle(fontFeatures: [FontFeature.tabularFigures()])),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: ratio.clamp(0, 1),
            minHeight: 7,
            backgroundColor: const Color(0x1AFFFFFF),
            color: color,
          ),
        ),
      ],
    );
  }
}

class _FactGrid extends StatelessWidget {
  const _FactGrid({required this.items});

  final List<({String label, String value})> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 520 ? 4 : 2;
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += columns) {
          final slice = items.sublist(i, i + columns > items.length ? items.length : i + columns);
          rows.add(
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < columns; j++) ...[
                      if (j > 0) const SizedBox(width: 8),
                      Expanded(
                        child: j < slice.length
                            ? Container(
                                padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                                decoration: BoxDecoration(
                                  color: const Color(0x0AFFFFFF),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(slice[j].label, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
                                    const SizedBox(height: 4),
                                    Text(slice[j].value, style: const TextStyle(fontWeight: FontWeight.w600, height: 1.3)),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }
        return Column(children: rows);
      },
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session});

  final TranscodeSession session;

  @override
  Widget build(BuildContext context) {
    final action = switch (session.action) {
      'remux' => folioT(context, I18nKeys.resourcesActionRemux),
      'audio' => folioT(context, I18nKeys.resourcesActionAudio),
      'video' => folioT(context, I18nKeys.resourcesActionVideo),
      _ => session.action,
    };
    final encode = session.action != 'video'
        ? folioT(context, I18nKeys.resourcesUnavailable)
        : switch (session.hardware) {
            'qsv' => folioT(context, I18nKeys.resourcesEncodeQsv),
            'vaapi' => folioT(context, I18nKeys.resourcesEncodeVaapi),
            _ => folioT(context, I18nKeys.resourcesEncodeSoftware),
          };
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0x0AFFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(session.fileName, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _Pill(action),
              _Pill(encode),
              _Pill('${folioT(context, I18nKeys.resourcesPid)} ${session.pid ?? folioT(context, I18nKeys.resourcesUnavailable)}', muted: true),
            ],
          ),
        ],
      ),
    );
  }
}

class _ProcessCard extends StatelessWidget {
  const _ProcessCard({required this.process});

  final ProcessResources process;

  @override
  Widget build(BuildContext context) {
    final role = switch (process.role) {
      'folio' => folioT(context, I18nKeys.resourcesRoleFolio),
      'database' => folioT(context, I18nKeys.resourcesRoleDatabase),
      'transcode' => folioT(context, I18nKeys.resourcesRoleTranscode),
      _ => process.role,
    };
    String percent(double? value) {
      if (value == null) return folioT(context, I18nKeys.resourcesUnavailable);
      return folioT(context, I18nKeys.resourcesPercent, {'n': value.toStringAsFixed(1)});
    }

    String bytes(int? size) {
      if (size == null || size < 0) return folioT(context, I18nKeys.resourcesUnavailable);
      if (size >= 1024 * 1024 * 1024) return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
      if (size >= 1024 * 1024) return '${(size / (1024 * 1024)).toStringAsFixed(1)} MB';
      if (size >= 1024) return '${(size / 1024).round()} KB';
      return '$size B';
    }

    final cpu = ((process.cpuPercent ?? 0) / 100).clamp(0.0, 1.0);
    final color = cpu >= 0.85
        ? FolioColors.danger
        : cpu >= 0.65
            ? FolioColors.copper
            : FolioColors.teal;

    String uptime(int? seconds) {
      if (seconds == null || seconds < 0) return folioT(context, I18nKeys.resourcesUnavailable);
      if (seconds < 60) return folioT(context, I18nKeys.resourcesSeconds, {'n': seconds});
      if (seconds < 3600) return folioT(context, I18nKeys.resourcesMinutes, {'n': (seconds / 60).round()});
      if (seconds < 86400) return folioT(context, I18nKeys.resourcesHours, {'n': (seconds / 3600).toStringAsFixed(1)});
      return folioT(context, I18nKeys.resourcesDays, {'n': (seconds / 86400).toStringAsFixed(1)});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Pill(role, copper: process.role == 'folio'),
            const SizedBox(width: 8),
            Expanded(child: Text(process.name, style: const TextStyle(fontWeight: FontWeight.w600))),
            Text(
              '${folioT(context, I18nKeys.resourcesPid)} ${process.pid}',
              style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: cpu,
            minHeight: 6,
            backgroundColor: const Color(0x1AFFFFFF),
            color: color,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 4,
          children: [
            Text('${folioT(context, I18nKeys.resourcesCpu)} ${percent(process.cpuPercent)}', style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
            Text('${folioT(context, I18nKeys.resourcesMemory)} ${bytes(process.memoryBytes)}', style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
            Text('${folioT(context, I18nKeys.resourcesThreads)} ${process.threads ?? folioT(context, I18nKeys.resourcesUnavailable)}', style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
            Text('${folioT(context, I18nKeys.resourcesUptime)} ${uptime(process.uptimeSeconds)}', style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
          ],
        ),
      ],
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill(this.text, {this.muted = false, this.copper = false});

  final String text;
  final bool muted;
  final bool copper;

  @override
  Widget build(BuildContext context) {
    final color = muted
        ? FolioColors.inkMuted
        : copper
            ? FolioColors.copper
            : FolioColors.teal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}
