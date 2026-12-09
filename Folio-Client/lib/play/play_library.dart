import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/play/playback_catalog_context.dart';
import 'package:folio/play/playback_prepare_meta.dart';
import 'package:folio/play/player_page.dart';
import 'package:folio/widget/dialog/select_dialog.dart';
import 'package:folio/i18n/folio_i18n.dart';

export 'package:folio/play/playback_catalog_context.dart';
export 'package:folio/play/playback_prepare_meta.dart';

Future<void> playLibraryFiles(
  BuildContext context,
  WidgetRef ref,
  List<LibraryFileBrief> files, {
  String? posterUrl,
  PlaybackPrepareMeta? meta,
  PlaybackCatalogContext? catalog,
  int? resumePositionMs,
  bool fetchResume = true,
}) async {
  if (files.isEmpty) return;
  final chosen = files.length == 1 ? files.first : await chooseLibraryFile(context, files);
  if (chosen == null || !context.mounted) return;
  final api = ref.read(apiClientProvider);
  final resolvedMeta = meta == null
      ? null
      : PlaybackPrepareMeta(
          title: meta.title,
          subtitle: meta.subtitle,
          playbackTitle: meta.playbackTitle,
          kindLabel: meta.kindLabel,
          year: meta.year,
          runtimeLabel: meta.runtimeLabel ??
              (chosen.durationMs == null
                  ? null
                  : formatRuntimeMs(chosen.durationMs!)),
          genres: meta.genres,
          ratings: meta.ratings,
        );
  var resume = resumePositionMs;
  if (resume == null && fetchResume) {
    try {
      final progress = await api.get(
        ApiPath.playback.progress,
        queryParameters: {'libraryFileId': chosen.id},
        parser: jsonParser(PlaybackProgress.fromJson),
      );
      resume = progress.resumePositionMs;
    } on ApiFailure {
      resume = null;
    }
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PlayerPage(
        api: api,
        fileId: chosen.id,
        fileName: chosen.fileName,
        posterUrl: posterUrl,
        prepareMeta: resolvedMeta,
        catalog: catalog,
        resumePositionMs: resume,
      ),
    ),
  );
}

String formatRuntimeMs(int ms) {
  final total = (ms / 1000).round();
  final hours = total ~/ 3600;
  final minutes = (total % 3600) ~/ 60;
  if (hours > 0) return folioTranslate('common.hoursMinutes', {'h': hours, 'm': minutes});
  if (minutes > 0) return folioTranslate('common.minutesOnly', {'m': minutes});
  return folioTranslate('common.secondsOnly', {'s': total});
}

Future<LibraryFileBrief?> chooseLibraryFile(
  BuildContext context,
  List<LibraryFileBrief> files,
) {
  return FolioSelectDialog.show<LibraryFileBrief>(
    context,
    title: folioTranslate('player.pickFile'),
    options: [
      for (final file in files) FolioSelectOption(value: file, label: file.fileName),
    ],
    equals: (a, b) => a.id == b.id,
  );
}
