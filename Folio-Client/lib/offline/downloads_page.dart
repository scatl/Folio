import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/i18n/keys.generated.dart';
import 'package:folio/offline/offline_item.dart';
import 'package:folio/offline/offline_manager.dart';
import 'package:folio/offline/offline_store.dart';
import 'package:folio/play/format.dart';
import 'package:folio/play/play_continue.dart';
import 'package:folio/play/playback_catalog_context.dart';
import 'package:folio/play/playback_prepare_meta.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/dialog/confirm_dialog.dart';
import 'package:folio/widget/folio_widgets.dart';

class DownloadsPage extends ConsumerWidget {
  const DownloadsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(offlineManagerProvider);
    final sections = _sections(ui.items);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
                child: Row(
                  children: [
                    IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                    Expanded(
                      child: Text(
                        folioT(context, I18nKeys.navDownloads),
                        style: folioDisplay(size: 22, weight: FontWeight.w400),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: sections.isEmpty
                    ? Center(
                        child: EmptyHint(
                          title: folioT(context, I18nKeys.offlineEmpty),
                          body: folioT(context, I18nKeys.offlineEmptyHint),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: sections.length,
                        itemBuilder: (context, index) {
                          final section = sections[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: section.movie != null
                                ? _DownloadRow(item: section.movie!)
                                : _SeriesDownloadGroup(items: section.episodes),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DownloadSection {
  const _DownloadSection.movie(this.movie) : episodes = const [];
  const _DownloadSection.series(this.episodes) : movie = null;

  final OfflineItem? movie;
  final List<OfflineItem> episodes;
}

List<_DownloadSection> _sections(List<OfflineItem> items) {
  final sections = <_DownloadSection>[];
  final seenSeries = <int>{};
  for (final item in items) {
    if (item.kind != 'series') {
      sections.add(_DownloadSection.movie(item));
      continue;
    }
    final workId = item.workId;
    if (!seenSeries.add(workId)) continue;
    final episodes = [
      for (final row in items)
        if (row.kind == 'series' && row.workId == workId) row,
    ]..sort((a, b) {
        final season = (a.seasonNumber ?? 0).compareTo(b.seasonNumber ?? 0);
        if (season != 0) return season;
        return (a.episodeNumber ?? 0).compareTo(b.episodeNumber ?? 0);
      });
    sections.add(_DownloadSection.series(episodes));
  }
  return sections;
}

class _DownloadRow extends ConsumerWidget {
  const _DownloadRow({required this.item});

  final OfflineItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = _statusLabel(context, item);
    final size = _sizeLabel(item);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: _ProgressFill(
        item: item,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => _onPrimary(context, ref, item),
            onLongPress: () => _delete(context, ref, item),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
              child: Row(
                children: [
                  _Poster(item: item, width: 44, height: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(
                          [status, if (size.isNotEmpty) size].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  _ItemActions(item: item),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SeriesDownloadGroup extends StatelessWidget {
  const _SeriesDownloadGroup({required this.items});

  final List<OfflineItem> items;

  @override
  Widget build(BuildContext context) {
    final first = items.first;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: ColoredBox(
        color: const Color(0xCC12151C),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Poster(item: first, width: 44, height: 64),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_seriesTitle(first), maxLines: 1, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 4),
                        Text(
                          folioT(context, I18nKeys.commonCountEpisodes, {'n': items.length}),
                          style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 520 ? 6 : 4;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 1.35,
                    ),
                    itemBuilder: (context, index) => _EpisodeDownloadCell(item: items[index]),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EpisodeDownloadCell extends ConsumerWidget {
  const _EpisodeDownloadCell({required this.item});

  final OfflineItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloading = item.status == OfflineStatus.downloading && item.sizeBytes != null && item.sizeBytes! > 0;
    final detail = downloading ? '${(item.ratio * 100).round()}%' : _statusLabel(context, item);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: _ProgressFill(
        item: item,
        base: const Color(0x661A1F2A),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: () => _onPrimary(context, ref, item),
            onLongPress: () => _delete(context, ref, item),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _episodeCode(item),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ),
                      _ItemActions(item: item, compact: true),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: FolioColors.inkMuted, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemActions extends ConsumerWidget {
  const _ItemActions({required this.item, this.compact = false});

  final OfflineItem item;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Widget action(IconData icon, String tooltip, VoidCallback onPressed) {
      return IconButton(
        tooltip: tooltip,
        visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
        padding: compact ? EdgeInsets.zero : null,
        constraints: compact ? const BoxConstraints(minWidth: 22, minHeight: 22) : null,
        style: compact
            ? IconButton.styleFrom(
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                minimumSize: const Size(22, 22),
                padding: EdgeInsets.zero,
              )
            : null,
        onPressed: onPressed,
        icon: Icon(icon, size: compact ? 16 : 24),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (item.status == OfflineStatus.completed)
          action(Icons.play_arrow_rounded, folioT(context, I18nKeys.commonPlay), () => _play(context, ref, item))
        else if (item.status == OfflineStatus.downloading || item.status == OfflineStatus.queued)
          action(
            Icons.pause_rounded,
            folioT(context, I18nKeys.offlinePause),
            () => ref.read(offlineManagerProvider.notifier).pause(item.fileId),
          )
        else
          action(
            Icons.play_arrow_rounded,
            folioT(context, I18nKeys.offlineResume),
            () => ref.read(offlineManagerProvider.notifier).resume(item.fileId),
          ),
        if (!compact)
          action(Icons.delete_outline_rounded, folioT(context, I18nKeys.commonDelete), () => _delete(context, ref, item)),
      ],
    );
  }
}

class _ProgressFill extends StatelessWidget {
  const _ProgressFill({
    required this.item,
    required this.child,
    this.base = const Color(0xCC12151C),
  });

  final OfflineItem item;
  final Widget child;
  final Color base;

  @override
  Widget build(BuildContext context) {
    final ratio = (item.status == OfflineStatus.completed ? 1.0 : item.ratio).clamp(0.0, 1.0);
    final done = item.status == OfflineStatus.completed;
    final failed = item.status == OfflineStatus.failed;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: base)),
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: ratio,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: failed
                        ? [
                            FolioColors.danger.withValues(alpha: 0.12),
                            FolioColors.danger.withValues(alpha: 0.22),
                          ]
                        : [
                            FolioColors.teal.withValues(alpha: done ? 0.12 : 0.18),
                            FolioColors.copper.withValues(alpha: done ? 0.14 : 0.24),
                          ],
                  ),
                ),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _Poster extends StatelessWidget {
  const _Poster({required this.item, required this.width, required this.height});

  final OfflineItem item;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: FutureBuilder<String?>(
          future: OfflineStore.posterPath(item.fileId),
          builder: (context, snap) {
            final path = snap.data;
            if (path != null && File(path).existsSync()) {
              return Image.file(File(path), fit: BoxFit.cover);
            }
            return PosterImage(url: item.posterUrl, fallback: item.workTitle ?? item.title);
          },
        ),
      ),
    );
  }
}

String _seriesTitle(OfflineItem item) {
  final work = item.workTitle?.trim();
  if (work != null && work.isNotEmpty) return work;
  final subtitle = item.subtitle?.trim() ?? '';
  if (subtitle.contains(' · ')) return subtitle.split(' · ').first;
  return item.title;
}

String _episodeCode(OfflineItem item) {
  final season = item.seasonNumber;
  final episode = item.episodeNumber;
  if (season != null && episode != null) {
    return 'S${season}E$episode';
  }
  return item.title;
}

String _statusLabel(BuildContext context, OfflineItem item) {
  return switch (item.status) {
    OfflineStatus.downloading => folioT(context, I18nKeys.offlineDownloading),
    OfflineStatus.queued => folioT(context, I18nKeys.offlineWaiting),
    OfflineStatus.paused => folioT(context, I18nKeys.offlinePaused),
    OfflineStatus.failed => folioLocalize(context, item.error ?? I18nKeys.offlineFailed),
    OfflineStatus.completed => folioT(context, I18nKeys.offlineCompleted),
  };
}

String _sizeLabel(OfflineItem item) {
  if (item.sizeBytes != null && item.sizeBytes! > 0) {
    if (item.status == OfflineStatus.completed) return formatBytes(item.sizeBytes!);
    return '${formatBytes(item.downloadedBytes)} / ${formatBytes(item.sizeBytes!)}';
  }
  if (item.downloadedBytes > 0) return formatBytes(item.downloadedBytes);
  return '';
}

Future<void> _onPrimary(BuildContext context, WidgetRef ref, OfflineItem item) async {
  if (item.status == OfflineStatus.completed) {
    await _play(context, ref, item);
    return;
  }
  if (item.status == OfflineStatus.downloading || item.status == OfflineStatus.queued) {
    await ref.read(offlineManagerProvider.notifier).pause(item.fileId);
    return;
  }
  await ref.read(offlineManagerProvider.notifier).resume(item.fileId);
}

Future<void> _play(BuildContext context, WidgetRef ref, OfflineItem item) async {
  final poster = await OfflineStore.posterPath(item.fileId);
  if (!context.mounted) return;
  await playLibraryFile(
    context,
    ref,
    fileId: item.fileId,
    fileName: item.fileName,
    posterUrl: poster ?? item.posterUrl,
    fetchResume: true,
    catalog: item.workId > 0
        ? PlaybackCatalogContext(
            workId: item.workId,
            kind: item.kind,
            seasonNumber: item.seasonNumber,
            episodeNumber: item.episodeNumber,
            showCatalog: item.kind == 'series',
          )
        : null,
    meta: PlaybackPrepareMeta(
      title: item.title,
      subtitle: item.subtitle,
      playbackTitle: item.title,
      kindLabel: item.kind == 'series' ? folioTranslate(I18nKeys.commonSeries) : folioTranslate(I18nKeys.commonMovie),
    ),
  );
}

Future<void> _delete(BuildContext context, WidgetRef ref, OfflineItem item) async {
  final inProgress = item.status == OfflineStatus.downloading || item.status == OfflineStatus.queued;
  final confirmed = await ConfirmDialog.show(
    context,
    title: folioT(context, inProgress ? I18nKeys.offlineCancel : I18nKeys.commonDelete),
    message: folioT(context, inProgress ? I18nKeys.offlineCancelConfirm : I18nKeys.offlineDeleteConfirm, {'title': item.title}),
    destructive: true,
    confirmText: folioT(context, inProgress ? I18nKeys.offlineCancel : I18nKeys.commonDelete),
  );
  if (confirmed != true) return;
  await ref.read(offlineManagerProvider.notifier).remove(item.fileId);
}
