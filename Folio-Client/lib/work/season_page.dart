import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/play/play_continue.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/theme/artwork_color.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/image_source.dart';
import 'package:folio/util/save_artwork.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:folio/work/season_ui_state.dart';
import 'package:folio/work/season_view_model.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

class SeasonPage extends ConsumerWidget {
  const SeasonPage({super.key, required this.workId, required this.seasonNumber});

  final int workId;
  final int seasonNumber;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    final key = SeasonKey(workId, seasonNumber);
    final ui = ref.watch(seasonProvider(key));
    final detail = ui.detail;
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: detail == null
            ? SafeArea(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    IconButton(
                      onPressed: () => _leave(context),
                      icon: const Icon(Icons.arrow_back, color: FolioColors.ink),
                      tooltip: folioT(context, 'common.back'),
                    ),
                    Expanded(
                      child: Center(
                        child: ui.loading
                            ? const FolioLoading()
                            : EmptyHint(
                                title: folioT(context, 'work.seasonLoadTitle'),
                                body: ui.error ?? folioT(context, 'common.tryLater'),
                                error: true,
                                action: EmptyHintAction(
                                  label: folioT(context, 'common.retry'),
                                  onPressed: () => ref.read(seasonProvider(key).notifier).load(),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              )
            : _SeasonBody(
                workId: workId,
                detail: detail,
                progress: ui.progress,
                onBack: () => _leave(context),
              ),
      ),
    );
  }

  void _leave(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RouterPath.work(workId));
    }
  }
}

TextStyle _seasonText({
  Color color = FolioColors.ink,
  double size = 14,
  double? height,
  FontWeight? weight,
}) {
  return TextStyle(
    fontFamily: folioSystemFont(),
    color: color,
    fontSize: size,
    height: height,
    fontWeight: weight,
  );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 12),
      child: Text(title, style: folioDisplay(size: 18, color: FolioColors.copper)),
    );
  }
}

class _SeasonBody extends ConsumerStatefulWidget {
  const _SeasonBody({
    required this.workId,
    required this.detail,
    required this.onBack,
    this.progress,
  });

  final int workId;
  final SeasonDetail detail;
  final PlaybackProgress? progress;
  final VoidCallback onBack;

  @override
  ConsumerState<_SeasonBody> createState() => _SeasonBodyState();
}

class _SeasonBodyState extends ConsumerState<_SeasonBody> {
  static const _posterHeight = 156.0;

  final _scroll = ScrollController();
  double _offset = 0;
  Color _background = FolioColors.bgDeep;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!mounted) return;
      setState(() => _offset = _scroll.offset);
    });
    _loadBackground();
  }

  @override
  void didUpdateWidget(covariant _SeasonBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = widget.detail.backdropUrl ?? widget.detail.posterUrl;
    final previous = oldWidget.detail.backdropUrl ?? oldWidget.detail.posterUrl;
    if (next != previous) _loadBackground();
  }

  Future<void> _loadBackground() async {
    final url = widget.detail.backdropUrl ?? widget.detail.posterUrl;
    if (url == null || url.isEmpty) {
      if (mounted) setState(() => _background = FolioColors.bgDeep);
      return;
    }
    try {
      final color = await artworkBackground(url);
      if (mounted) setState(() => _background = color);
    } catch (_) {
      if (mounted) setState(() => _background = FolioColors.bgDeep);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final backdropHeight = top + constraints.maxWidth * 2 / 3;
        final shift = _offset * 0.72;
        final barFade = (_offset / (backdropHeight * 0.55)).clamp(0.0, 1.0);
        return Stack(
          children: [
            Positioned.fill(child: ColoredBox(color: _background)),
            Positioned(
              top: -shift,
              left: 0,
              right: 0,
              height: backdropHeight,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  PosterImage(
                    url: detail.backdropUrl ?? detail.posterUrl,
                    fallback: detail.heading,
                    sizeKind: detail.backdropUrl != null
                        ? (detail.backdropIsStill ? ImageSizeKind.still : ImageSizeKind.backdrop)
                        : ImageSizeKind.poster,
                  ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          const Color(0x99080A0E),
                          const Color(0x66080A0E),
                          const Color(0xB3080A0E),
                          _background,
                        ],
                        stops: const [0, 0.42, 0.75, 1],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            CustomScrollView(
              controller: _scroll,
              slivers: [
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      SizedBox(height: backdropHeight - _posterHeight / 2),
                      _SeasonHero(
                        workId: widget.workId,
                        detail: detail,
                        progress: widget.progress,
                      ),
                    ],
                  ),
                ),
                SliverToBoxAdapter(child: _SectionTitle(folioT(context, 'work.episodesHeading', {'n': detail.episodes.length}))),
                if (detail.episodes.isEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Text(folioT(context, 'work.seasonEmptyEpisodes'), style: _seasonText(color: FolioColors.inkMuted)),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    sliver: SliverList.separated(
                      itemCount: detail.episodes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final episode = detail.episodes[index];
                        return _EpisodeCard(
                          workId: widget.workId,
                          seasonNumber: detail.seasonNumber,
                          episode: episode,
                        );
                      },
                    ),
                  ),
                if (detail.cast.isNotEmpty)
                  SliverToBoxAdapter(child: _PeopleBlock(title: folioT(context, 'common.cast'), people: detail.cast)),
                if (detail.crew.isNotEmpty)
                  SliverToBoxAdapter(child: _PeopleBlock(title: folioT(context, 'work.crew'), people: detail.crew)),
                if (detail.videos.isNotEmpty) SliverToBoxAdapter(child: _VideoBlock(videos: detail.videos)),
                if (detail.posters.length > 1)
                  SliverToBoxAdapter(child: _PosterBlock(posters: detail.posters)),
                if (detail.externalIds.isNotEmpty) SliverToBoxAdapter(child: _ExternalBlock(detail: detail)),
                SliverToBoxAdapter(child: SizedBox(height: MediaQuery.paddingOf(context).bottom + 28)),
              ],
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ColoredBox(
                color: _background.withValues(alpha: barFade),
                child: Padding(
                  padding: EdgeInsets.only(top: top),
                  child: SizedBox(
                    height: 48,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        onPressed: widget.onBack,
                        icon: const Icon(Icons.arrow_back, color: FolioColors.ink),
                        tooltip: folioT(context, 'common.back'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SeasonHero extends ConsumerWidget {
  const _SeasonHero({
    required this.workId,
    required this.detail,
    this.progress,
  });

  final int workId;
  final SeasonDetail detail;
  final PlaybackProgress? progress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = detail.overview?.trim();
    final secondTitle = _secondTitle(detail);
    final inSeason = progress != null && progress!.seasonNumber == detail.seasonNumber;
    final playable = detail.episodes.any((episode) => episode.files.isNotEmpty);
    final hint = inSeason
        ? [
            if (progress!.episodeLabel.isNotEmpty) progress!.episodeLabel,
            if (progress!.resumePositionMs != null && progress!.resumePositionMs! > 0)
              folioT(context, 'player.resumeAt', {'time': formatPlaybackClock(progress!.resumePositionMs!)})
            else
              folioT(context, 'player.nextEpisode'),
          ].join(' · ')
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 104,
              height: _SeasonBodyState._posterHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: FolioColors.lineStrong),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: PosterImage(url: detail.posterUrl, fallback: 'S${detail.seasonNumber}'),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 0, 28, 8),
          child: Column(
            children: [
              Text(detail.heading, textAlign: TextAlign.center, style: folioDisplay(size: 30)),
              if (secondTitle != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    secondTitle,
                    textAlign: TextAlign.center,
                    style: _seasonText(color: FolioColors.inkMuted, size: 15, height: 1.3),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (detail.runtimeLabel != null || detail.averageScore != null || detail.episodes.isNotEmpty)
                _MetricRow(
                  items: [
                    if (detail.runtimeLabel != null)
                      (value: _metricRuntime(detail.runtimeLabel!), label: folioT(context, 'work.seasonRuntime'), mark: null, glyph: null),
                    if (detail.averageScore != null) (value: detail.averageScore!, label: folioT(context, 'work.episodeAvgScore'), mark: null, glyph: null),
                    if (detail.episodes.isNotEmpty)
                      (
                        value: '${detail.localEpisodeCount}/${detail.episodes.length}',
                        label: folioT(context, 'work.localVsCatalog'),
                        mark: detail.localEpisodeCount >= detail.episodes.length ? FolioColors.teal : FolioColors.copper,
                        glyph: detail.localEpisodeCount >= detail.episodes.length
                            ? Icons.check_rounded
                            : Icons.priority_high_rounded,
                      ),
                  ],
                ),
              if (playable) ...[
                const SizedBox(height: 16),
                Center(
                  child: FilledButton.icon(
                    onPressed: () => playSeasonFirstEpisode(
                      context,
                      ref,
                      workId: workId,
                      workTitle: detail.workTitle,
                      seasonNumber: detail.seasonNumber,
                      posterUrl: detail.posterUrl,
                      preferProgress: inSeason ? progress : null,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(inSeason ? folioT(context, 'work.continueWatching') : folioT(context, 'work.playSeason')),
                  ),
                ),
                if (hint != null && hint.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Center(
                      child: Text(hint, textAlign: TextAlign.center, style: _seasonText(color: FolioColors.inkMuted, size: 12)),
                    ),
                  ),
              ],
              if (overview != null && overview.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(overview, style: _seasonText(color: FolioColors.inkMuted, size: 14, height: 1.55)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

String? _secondTitle(SeasonDetail detail) {
  final work = detail.workTitle.trim();
  if (work.isNotEmpty && work != detail.heading) return work;
  final original = detail.originalTitle.trim();
  if (original.isNotEmpty && original != detail.heading) return original;
  return null;
}

String _metricRuntime(String label) {
  return label.replaceAll(' ', '').replaceAll(RegExp(r'分钟|分鐘|min'), folioTranslate('work.minutesShort'));
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({required this.items});

  final List<({String value, String label, Color? mark, IconData? glyph})> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: _Metric(value: items[i].value, label: items[i].label, mark: items[i].mark, glyph: items[i].glyph)),
        ],
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.value, required this.label, this.mark, this.glyph});

  final String value;
  final String label;
  final Color? mark;
  final IconData? glyph;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
      decoration: BoxDecoration(
        color: const Color(0x6B0A0C10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FolioColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Align(
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  softWrap: false,
                  textAlign: TextAlign.center,
                  style: folioDisplay(size: 17, weight: FontWeight.w800),
                ),
                if (mark != null) ...[
                  const SizedBox(width: 4),
                  DecoratedBox(
                    decoration: BoxDecoration(color: mark, shape: BoxShape.circle),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: Center(
                        child: Icon(glyph ?? Icons.check_rounded, size: 12, color: FolioColors.bgDeep),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            textAlign: TextAlign.center,
            style: _seasonText(color: FolioColors.inkFaint, size: 11),
          ),
        ],
      ),
    );
  }
}

class _EpisodeCard extends StatelessWidget {
  const _EpisodeCard({
    required this.workId,
    required this.seasonNumber,
    required this.episode,
  });

  final int workId;
  final int seasonNumber;
  final EpisodeRow episode;

  @override
  Widget build(BuildContext context) {
    final title = episode.title?.trim();
    final overview = episode.overview?.trim();
    final score = episode.voteAverage != null && episode.voteAverage! > 0 ? episode.voteAverage!.toStringAsFixed(1) : null;
    final meta = [
      if (episode.airDate?.trim().isNotEmpty == true) episode.airDate!.trim(),
      if (episode.runtimeMinutes != null) folioT(context, 'common.minutes', {'n': episode.runtimeMinutes}),
      if (episode.absoluteNumber != null) folioT(context, 'work.absoluteEpisode', {'n': episode.absoluteNumber}),
      if (score != null && episode.voteCount != null) folioT(context, 'work.votes', {'n': episode.voteCount}),
    ].join(' · ');
    return Material(
      color: const Color(0x08FFFFFF),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => context.push(RouterPath.episode(workId, seasonNumber, episode.number)),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: FolioColors.line),
          ),
          child: _EpisodeLine(
            still: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(color: FolioColors.bgSoft),
                  PosterImage(
                    url: episode.stillUrl,
                    fallback: '${episode.number}',
                    sizeKind: ImageSizeKind.still,
                    fit: BoxFit.contain,
                  ),
                  if (episode.files.isNotEmpty)
                    const Positioned(
                      left: 4,
                      bottom: 4,
                      child: _LocalBadge(),
                    ),
                ],
              ),
            ),
            copy: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          '${episode.number}、',
                          style: _seasonText(weight: FontWeight.w600, height: 1.3, color: FolioColors.copper),
                        ),
                        Expanded(
                          child: Text(
                            (title == null || title.isEmpty) ? folioT(context, 'common.untitled') : title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _seasonText(weight: FontWeight.w600, height: 1.3, color: FolioColors.copper),
                          ),
                        ),
                        if (score != null)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Text(score, style: _seasonText(color: FolioColors.copper, weight: FontWeight.w700)),
                          ),
                      ],
                    ),
                    if (meta.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(meta, style: _seasonText(color: FolioColors.inkFaint, size: 12)),
                      ),
                    if (overview != null && overview.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          overview,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: _seasonText(color: FolioColors.inkMuted, size: 13, height: 1.4),
                        ),
                      ),
                  ],
                ),
            ),
          ),
        ),
      );
  }
}

class _EpisodeLine extends MultiChildRenderObjectWidget {
  _EpisodeLine({required Widget still, required Widget copy}) : super(children: [still, copy]);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEpisodeLine();
}

class _EpisodeLineParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEpisodeLine extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _EpisodeLineParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _EpisodeLineParentData> {
  static const _gap = 10.0;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _EpisodeLineParentData) {
      child.parentData = _EpisodeLineParentData();
    }
  }

  RenderBox get _still => firstChild!;

  RenderBox get _copy => childAfter(firstChild!)!;

  @override
  void performLayout() {
    final maxWidth = constraints.maxWidth;
    final copy = _copy;
    final still = _still;
    var textWidth = maxWidth * 0.62;
    copy.layout(BoxConstraints.tightFor(width: textWidth), parentUsesSize: true);
    var stillWidth = copy.size.height * 16 / 9;
    if (stillWidth < 96) stillWidth = 96;
    if (stillWidth > maxWidth * 0.5) stillWidth = maxWidth * 0.5;
    textWidth = maxWidth - stillWidth - _gap;
    if (textWidth < 80) {
      textWidth = 80;
      stillWidth = maxWidth - textWidth - _gap;
    }
    copy.layout(BoxConstraints.tightFor(width: textWidth), parentUsesSize: true);
    const scale = 0.86;
    final boxHeight = copy.size.height * scale;
    var boxWidth = boxHeight * 16 / 9;
    if (boxWidth > maxWidth * 0.46) boxWidth = maxWidth * 0.46;
    final fittedTextWidth = maxWidth - boxWidth - _gap;
    copy.layout(BoxConstraints.tightFor(width: fittedTextWidth), parentUsesSize: true);
    final top = (copy.size.height - boxHeight) / 2;
    still.layout(BoxConstraints.tightFor(width: boxWidth, height: boxHeight), parentUsesSize: true);
    (_still.parentData as _EpisodeLineParentData).offset = Offset(0, top < 0 ? 0 : top);
    (_copy.parentData as _EpisodeLineParentData).offset = Offset(boxWidth + _gap, 0);
    size = constraints.constrain(Size(maxWidth, copy.size.height));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    return defaultHitTestChildren(result, position: position);
  }
}

class _LocalBadge extends StatelessWidget {
  const _LocalBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: const Color(0xC7080A0E),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: FolioColors.copper.withValues(alpha: 0.55)),
      ),
      child: Text(folioT(context, 'work.local'), style: _seasonText(color: FolioColors.copper, size: 10)),
    );
  }
}

class _PeopleBlock extends StatelessWidget {
  const _PeopleBlock({required this.title, required this.people});

  final String title;
  final List<WorkCredit> people;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title),
        SizedBox(
          height: 148,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: people.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final person = people[index];
              final tile = SizedBox(
                width: 84,
                child: Column(
                  children: [
                    ClipOval(
                      child: SizedBox(
                        width: 72,
                        height: 72,
                        child: PosterImage(
                          url: person.profileUrl,
                          fallback: person.name.isEmpty ? '·' : person.name.characters.first,
                          sizeKind: ImageSizeKind.profile,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: _seasonText(size: 13)),
                    Text(person.subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: _seasonText(color: FolioColors.inkFaint, size: 11, height: 1.25)),
                  ],
                ),
              );
              final provider = person.provider.trim();
              final externalId = person.externalId.trim();
              if (provider.isEmpty || externalId.isEmpty) return tile;
              return InkWell(
                onTap: () => context.push(RouterPath.person(provider, externalId)),
                borderRadius: BorderRadius.circular(12),
                child: tile,
              );
            },
          ),
        ),
      ],
    );
  }
}

class _VideoBlock extends StatelessWidget {
  const _VideoBlock({required this.videos});

  final List<WorkVideo> videos;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(folioT(context, 'player.relatedVideos')),
        for (final video in videos)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: FolioColors.line),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(video.heading, style: _seasonText(weight: FontWeight.w600)),
                        const SizedBox(height: 2),
                        Text(video.meta, style: _seasonText(color: FolioColors.inkFaint, size: 12)),
                      ],
                    ),
                  ),
                  if (video.url != null)
                    TextButton(
                      onPressed: () => _open(video.url!),
                      child: Text(folioT(context, 'work.open')),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

class _PosterBlock extends StatelessWidget {
  const _PosterBlock({required this.posters});

  final List<WorkArtwork> posters;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(folioT(context, 'work.seasonPosters', {'n': posters.length})),
        SizedBox(
          height: 168,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: posters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final poster = posters[index];
              return GestureDetector(
                onLongPress: () => saveArtworkToGallery(context, poster.remoteUrl),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 112,
                    child: PosterImage(url: poster.remoteUrl, fallback: '${index + 1}'),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _ExternalBlock extends StatelessWidget {
  const _ExternalBlock({required this.detail});

  final SeasonDetail detail;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(folioT(context, 'work.externalIds')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in detail.externalIds)
                _ExternalCard(item: item, url: _href(item)),
            ],
          ),
        ),
      ],
    );
  }

  String? _href(WorkExternalId item) {
    final id = item.externalId.trim();
    if (id.startsWith('http://') || id.startsWith('https://')) return id;
    final series = detail.seriesTmdbId?.trim();
    switch (item.provider) {
      case 'tmdb':
        if (series == null || series.isEmpty) return null;
        return 'https://www.themoviedb.org/tv/$series/season/${detail.seasonNumber}';
      case 'wikidata':
        return 'https://www.wikidata.org/wiki/$id';
      case 'tvdb':
        return 'https://www.thetvdb.com/dereferrer/season/$id';
      default:
        return item.urlFor('series');
    }
  }
}

class _ExternalCard extends StatelessWidget {
  const _ExternalCard({required this.item, required this.url});

  final WorkExternalId item;
  final String? url;

  @override
  Widget build(BuildContext context) {
    final card = Container(
      width: 168,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FolioColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.title, style: _seasonText(color: FolioColors.inkFaint, size: 12)),
          const SizedBox(height: 2),
          Text(item.externalId, maxLines: 1, overflow: TextOverflow.ellipsis, style: _seasonText(weight: FontWeight.w600)),
        ],
      ),
    );
    final target = url;
    if (target == null) return card;
    return InkWell(
      onTap: () async {
        final uri = Uri.tryParse(target);
        if (uri == null) return;
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      },
      borderRadius: BorderRadius.circular(12),
      child: card,
    );
  }
}
