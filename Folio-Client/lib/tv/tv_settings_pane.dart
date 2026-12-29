import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/play/playback_resolve.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/tv/tv_focus.dart';
import 'package:folio/util/adult_content.dart';
import 'package:folio/util/ui_locale.dart';
import 'package:folio/wall/wall_page_view_model.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class TvSettingsPane extends ConsumerStatefulWidget {
  const TvSettingsPane({super.key});

  @override
  ConsumerState<TvSettingsPane> createState() => _TvSettingsPaneState();
}

class _TvSettingsPaneState extends ConsumerState<TvSettingsPane> {
  String _quality = 'default';
  String _subtitle = subtitlePrefMatch;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadPlayback);
  }

  Future<void> _loadPlayback() async {
    final quality = await readPlaybackQuality();
    final subtitle = await readSubtitlePreference();
    if (!mounted) return;
    setState(() {
      _quality = quality;
      _subtitle = subtitle;
    });
  }

  @override
  Widget build(BuildContext context) {
    final i18n = ref.watch(folioI18nProvider);
    final session = ref.watch(sessionProvider);
    final preference = session.uiLocale.isEmpty ? '' : session.uiLocale;
    final adult = normalizeAdultContent(session.adultContent);
    final qualities = offeredPlaybackQualities(null);
    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
      children: [
        Text(i18n.t('settings.title'), style: folioDisplay(size: 28, weight: FontWeight.w500)),
        const SizedBox(height: 22),
        Text(i18n.t('settings.uiLanguage'), style: const TextStyle(color: FolioColors.inkMuted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              label: i18n.t('common.followSystem'),
              selected: preference.isEmpty,
              autofocus: true,
              onPressed: () => _saveLocale(null, preference),
            ),
            for (final item in uiLocaleChoices)
              _Choice(
                label: item.$2,
                selected: preference == item.$1,
                onPressed: () => _saveLocale(item.$1, preference),
              ),
          ],
        ),
        const SizedBox(height: 28),
        Text(i18n.t('settings.adultContent'), style: const TextStyle(color: FolioColors.inkMuted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              label: i18n.t('settings.adultContentShow'),
              selected: adult == adultContentShow,
              onPressed: () => _saveAdult(adultContentShow, adult),
            ),
            _Choice(
              label: i18n.t('settings.adultContentBlur'),
              selected: adult == adultContentBlur,
              onPressed: () => _saveAdult(adultContentBlur, adult),
            ),
            _Choice(
              label: i18n.t('settings.adultContentHide'),
              selected: adult == adultContentHide,
              onPressed: () => _saveAdult(adultContentHide, adult),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text(i18n.t('player.quality'), style: const TextStyle(color: FolioColors.inkMuted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final id in qualities)
              _Choice(
                label: _qualityLabel(i18n, id),
                selected: id == _quality || (_quality == 'default' && id == 'original'),
                onPressed: () => _saveQuality(id),
              ),
          ],
        ),
        const SizedBox(height: 28),
        Text(i18n.t('tv.subtitleLanguage'), style: const TextStyle(color: FolioColors.inkMuted, fontWeight: FontWeight.w600)),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _Choice(
              label: i18n.t('tv.subtitleMatchName'),
              selected: _subtitle == subtitlePrefMatch,
              onPressed: () => _saveSubtitle(subtitlePrefMatch),
            ),
            _Choice(
              label: i18n.t('player.closeSubtitles'),
              selected: _subtitle == subtitlePrefOff,
              onPressed: () => _saveSubtitle(subtitlePrefOff),
            ),
            for (final item in const [('zh', '简体中文'), ('zh-Hant', '繁體中文'), ('en', 'English'), ('ja', '日本語'), ('ko', '한국어')])
              _Choice(
                label: item.$2,
                selected: _subtitle == item.$1,
                onPressed: () => _saveSubtitle(item.$1),
              ),
          ],
        ),
      ],
    );
  }

  String _qualityLabel(FolioI18nState i18n, String id) {
    return switch (id) {
      'auto' => i18n.t('player.qualityAuto'),
      '2160p-20' => i18n.t('player.quality2160'),
      '1080p-8' => i18n.t('player.quality1080'),
      '720p-4' => i18n.t('player.quality720'),
      '480p-1.5' => i18n.t('player.quality480'),
      _ => i18n.t('player.qualityOriginal'),
    };
  }

  Future<void> _saveQuality(String id) async {
    if (id == _quality || (_quality == 'default' && id == 'original')) return;
    await writePlaybackQuality(id);
    if (!mounted) return;
    setState(() => _quality = id);
  }

  Future<void> _saveSubtitle(String id) async {
    if (id == _subtitle) return;
    await writeSubtitlePreference(id);
    if (!mounted) return;
    setState(() => _subtitle = id);
  }

  Future<void> _saveLocale(String? next, String current) async {
    final normalized = next ?? '';
    if (normalized == current) return;
    try {
      final user = await ref.read(apiClientProvider).put(
            ApiPath.auth.uiLocale,
            data: {'uiLocale': next},
            parser: jsonParser(AuthUser.fromJson),
          );
      ref.read(sessionProvider.notifier).setUiLocale(user.uiLocale);
      await ref.read(folioI18nProvider.notifier).applyPreference(user.uiLocale);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(folioLocalize(context, failure.message))));
    }
  }

  Future<void> _saveAdult(String next, String current) async {
    if (next == current) return;
    try {
      final user = await ref.read(apiClientProvider).put(
            ApiPath.auth.adultContent,
            data: {'adultContent': next},
            parser: jsonParser(AuthUser.fromJson),
          );
      ref.read(sessionProvider.notifier).setAdultContent(normalizeAdultContent(user.adultContent));
      await ref.read(wallPageProvider.notifier).refresh();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(folioLocalize(context, failure.message))));
    }
  }
}

class _Choice extends StatelessWidget {
  const _Choice({required this.label, required this.selected, required this.onPressed, this.autofocus = false});

  final String label;
  final bool selected;
  final VoidCallback onPressed;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    return TvFocus(
      autofocus: autofocus,
      borderRadius: BorderRadius.circular(12),
      scale: 1.04,
      inset: 2,
      onPressed: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? FolioColors.copper : FolioColors.bgSoft,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? const Color(0xFF1A1208) : FolioColors.ink,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
