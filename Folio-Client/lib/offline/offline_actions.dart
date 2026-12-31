import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/i18n/keys.generated.dart';
import 'package:folio/api/entity/library_file.dart';
import 'package:folio/offline/offline_item.dart';
import 'package:folio/offline/offline_manager.dart';
import 'package:folio/play/play_library.dart';
import 'package:folio/router/router_path.dart';
import 'package:go_router/go_router.dart';

String offlineDownloadMenuLabel(BuildContext context, WidgetRef ref, List<LibraryFileBrief> files) {
  final ui = ref.watch(offlineManagerProvider);
  OfflineItem? best;
  for (final file in files) {
    final item = ui.item(file.id);
    if (item == null) continue;
    if (item.status == OfflineStatus.downloading) {
      best = item;
      break;
    }
    best ??= item;
    if (item.status == OfflineStatus.queued ||
        item.status == OfflineStatus.paused ||
        item.status == OfflineStatus.failed) {
      best = item;
    }
  }
  if (best == null) return folioT(context, I18nKeys.offlineDownload);
  if (files.length == 1 && best.status == OfflineStatus.completed) {
    return folioT(context, I18nKeys.offlineCompleted);
  }
  return switch (best.status) {
    OfflineStatus.downloading => folioT(context, I18nKeys.offlineDownloading),
    OfflineStatus.queued => folioT(context, I18nKeys.offlineWaiting),
    OfflineStatus.paused => folioT(context, I18nKeys.offlinePaused),
    OfflineStatus.failed => folioT(context, I18nKeys.offlineFailed),
    OfflineStatus.completed => folioT(context, I18nKeys.offlineDownload),
  };
}

bool _downloadInProgress(WidgetRef ref, List<LibraryFileBrief> files) {
  final ui = ref.read(offlineManagerProvider);
  for (final file in files) {
    final status = ui.item(file.id)?.status;
    if (status == OfflineStatus.downloading || status == OfflineStatus.queued) return true;
  }
  return false;
}

Future<void> enqueueWorkDownload(
  BuildContext context,
  WidgetRef ref,
  WorkDetail work,
) async {
  if (work.isSeries || work.files.isEmpty) return;
  if (_downloadInProgress(ref, work.files)) {
    context.push(RouterPath.downloads);
    return;
  }
  final chosen = work.files.length == 1
      ? work.files.first
      : await chooseLibraryFile(context, work.files, title: folioTranslate(I18nKeys.offlinePickFile));
  if (chosen == null || !context.mounted) return;
  await _enqueue(
    context,
    ref,
    OfflineEnqueue(
      file: chosen,
      workId: work.id,
      kind: 'movie',
      title: work.displayTitle,
      workTitle: work.displayTitle,
      posterUrl: work.posterUrl ?? work.backdropUrl,
    ),
  );
}

Future<void> enqueueEpisodeDownload(
  BuildContext context,
  WidgetRef ref,
  EpisodeDetail detail,
) async {
  final episode = detail.episode;
  if (episode.files.isEmpty) return;
  if (_downloadInProgress(ref, episode.files)) {
    context.push(RouterPath.downloads);
    return;
  }
  final chosen = episode.files.length == 1
      ? episode.files.first
      : await chooseLibraryFile(context, episode.files, title: folioTranslate(I18nKeys.offlinePickFile));
  if (chosen == null || !context.mounted) return;
  await _enqueue(
    context,
    ref,
    OfflineEnqueue(
      file: chosen,
      workId: detail.workId,
      kind: 'series',
      title: episode.heading,
      workTitle: detail.workTitle,
      subtitle: '${detail.workTitle} · ${detail.seasonHeading}',
      posterUrl: episode.stillUrl,
      seasonNumber: detail.seasonNumber,
      episodeNumber: episode.number,
    ),
  );
}

Future<void> _enqueue(BuildContext context, WidgetRef ref, OfflineEnqueue request) async {
  final key = await ref.read(offlineManagerProvider.notifier).enqueue(request);
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(folioT(context, key))));
}
