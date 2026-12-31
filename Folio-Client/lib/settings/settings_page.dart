import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/settings/settings_ui_state.dart';
import 'package:folio/settings/settings_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/scrape_language.dart';
import 'package:folio/widget/dialog/select_dialog.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';

class SettingsSectionPage extends ConsumerWidget {
  const SettingsSectionPage({super.key, required this.section});

  final String section;

  static String _sectionTitle(BuildContext context, String section) {
    return switch (section) {
      'source' => folioT(context, 'settings.source'),
      'playback' => folioT(context, 'settings.playback'),
      'match' => folioT(context, 'settings.match'),
      'worker' => folioT(context, 'settings.worker'),
      'advanced' => folioT(context, 'settings.advanced'),
      _ => folioT(context, 'settings.title'),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(settingsProvider);
    final vm = ref.read(settingsProvider.notifier);
    final fromLibrary = GoRouterState.of(context).uri.queryParameters['from'] == 'library';
    final title = _sectionTitle(context, section);
    final fields = switch (section) {
      'source' => _source(context, ui, vm, fromLibrary),
      'playback' => _playback(context, ui, vm),
      'match' => _match(context, ui, vm),
      'worker' => _worker(context, vm),
      'advanced' => _advanced(context, ui, vm),
      _ => const <Widget>[],
    };
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 12, 8),
                child: Row(
                  children: [
                    IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.arrow_back)),
                    Expanded(child: Text(title, style: folioDisplay(size: 22, weight: FontWeight.w400))),
                    if (!ui.loading)
                      IconButton(
                        tooltip: folioT(context, 'common.save'),
                        onPressed: ui.saving ? null : () => _save(context, vm),
                        icon: ui.saving ? const FolioSpinner() : const Icon(Icons.save_outlined),
                      ),
                  ],
                ),
              ),
              if (ui.error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(ui.error!, style: const TextStyle(color: FolioColors.danger, fontSize: 13)),
                ),
              Expanded(
                child: ui.loading && ui.snapshot == null
                    ? Center(child: Text(folioT(context, 'common.loading'), style: const TextStyle(color: FolioColors.inkMuted)))
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        children: [
                          if (section == 'source' && fromLibrary && ui.snapshot != null && !ui.snapshot!.tmdbApiKeyConfigured)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                folioT(context, 'settings.needTmdbFromLibrary'),
                                style: const TextStyle(color: FolioColors.copper, height: 1.4),
                              ),
                            ),
                          ...fields,
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save(BuildContext context, SettingsViewModel vm) async {
    final message = await vm.save();
    if (!context.mounted || message == null) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(folioLocalize(context, message))));
  }

  Future<void> _pickLanguage(BuildContext context, SettingsUiState ui, SettingsViewModel vm) async {
    if (!ui.languageEditable || ui.saving) return;
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: folioT(context, 'settings.scrapeLanguage'),
      hint: folioT(context, 'settings.scrapeLanguageEditableHint'),
      selected: ui.tmdbLanguage,
      options: [
        for (final item in scrapeLanguageChoices) FolioSelectOption(value: item.$1, label: item.$2),
      ],
    );
    if (selected == null) return;
    vm.setTmdbLanguage(selected);
  }

  List<Widget> _source(BuildContext context, SettingsUiState ui, SettingsViewModel vm, bool fromLibrary) => [
        if (ui.snapshot != null && !ui.snapshot!.tmdbApiKeyConfigured) ...[
          Text(
            fromLibrary
                ? folioT(context, 'settings.needTmdbFromLibrary')
                : folioT(context, 'settings.needTmdb'),
            style: const TextStyle(color: FolioColors.copper, height: 1.4),
          ),
          SizedBox(height: 8),
        ],
        Text(
          folioT(context, 'settings.sourceLede'),
          style: const TextStyle(color: FolioColors.inkMuted, height: 1.4),
        ),
        SizedBox(height: 12),
        _label('TMDB API Key'),
        TextField(
          controller: vm.tmdbKey,
          autofocus: ui.snapshot != null && !ui.snapshot!.tmdbApiKeyConfigured,
          autocorrect: false,
          decoration: InputDecoration(hintText: folioT(context, 'settings.tmdbKeyHint')),
          onTap: () => vm.selectMask(vm.tmdbKey),
        ),
        _label(folioT(context, 'settings.scrapeLanguage')),
        if (ui.languageEditable)
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: ui.saving ? null : () => _pickLanguage(context, ui, vm),
              child: InputDecorator(
                decoration: const InputDecoration(
                  isDense: true,
                  suffixIcon: Icon(Icons.chevron_right, color: FolioColors.inkFaint),
                ),
                child: Text(
                  scrapeLanguageLabel(ui.tmdbLanguage),
                  style: const TextStyle(color: FolioColors.ink, fontSize: 16, height: 1.25),
                ),
              ),
            ),
          )
        else
          InputDecorator(
            decoration: const InputDecoration(),
            child: Text(
              scrapeLanguageLabel(ui.snapshot?.tmdbLanguage),
              style: const TextStyle(color: FolioColors.ink, fontSize: 16, height: 1.25),
            ),
          ),
        SizedBox(height: 4),
        Text(
          ui.languageEditable
              ? folioT(context, 'settings.scrapeLanguageEditableHint')
              : folioT(context, 'settings.scrapeLanguageLockedHint'),
          style: const TextStyle(color: FolioColors.inkMuted, height: 1.4),
        ),
        _label('OMDb API Key'),
        TextField(
          controller: vm.omdbKey,
          autocorrect: false,
          decoration: InputDecoration(hintText: folioT(context, 'settings.omdbKeyHint')),
          onTap: () => vm.selectMask(vm.omdbKey),
        ),
        _label('TVDB API Key'),
        TextField(
          controller: vm.tvdbKey,
          autocorrect: false,
          decoration: InputDecoration(hintText: folioT(context, 'settings.tvdbKeyHint')),
          onTap: () => vm.selectMask(vm.tvdbKey),
        ),
        _label('TVDB PIN'),
        TextField(
          controller: vm.tvdbPin,
          autocorrect: false,
          decoration: InputDecoration(hintText: folioT(context, 'settings.pinLeaveBlank')),
          onTap: () => vm.selectMask(vm.tvdbPin),
        ),
        _label(folioT(context, 'settings.opensubtitlesKey')),
        TextField(
          controller: vm.opensubtitlesKey,
          autocorrect: false,
          decoration: InputDecoration(hintText: folioT(context, 'settings.opensubtitlesKeyHint')),
          onTap: () => vm.selectMask(vm.opensubtitlesKey),
        ),
      ];

  List<Widget> _playback(BuildContext context, SettingsUiState ui, SettingsViewModel vm) => [
        _label(folioT(context, 'settings.introSkipSeconds')),
        TextField(
          controller: vm.fields['playbackIgnoreBelowSeconds'],
          keyboardType: TextInputType.number,
        ),
        Text(
          folioT(context, 'settings.introSkipHint'),
          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
        ),
        _label(folioT(context, 'settings.outroCompleteSeconds')),
        TextField(
          controller: vm.fields['playbackCompleteRemainingSeconds'],
          keyboardType: TextInputType.number,
        ),
        Text(
          folioT(context, 'settings.outroCompleteHint'),
          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
        ),
        _label(folioT(context, 'settings.transcodeHw')),
        _choice(
          context,
          label: _transcodeHwLabel(context, ui.transcodeHw),
          enabled: !ui.saving,
          onTap: () => _pickTranscodeHw(context, ui, vm),
        ),
        Text(
          folioT(context, 'settings.transcodeHwHint'),
          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
        ),
        _label(folioT(context, 'settings.transcodeMaxVideo')),
        TextField(
          controller: vm.fields['transcodeMaxVideo'],
          keyboardType: TextInputType.number,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(folioT(context, 'settings.transcodeVideoEnabled')),
          subtitle: Text(
            folioT(context, 'settings.transcodeVideoEnabledHint'),
            style: const TextStyle(color: FolioColors.inkMuted),
          ),
          value: ui.transcodeVideoEnabled,
          activeThumbColor: FolioColors.copper,
          onChanged: ui.saving ? null : vm.setTranscodeVideoEnabled,
        ),
        _label(folioT(context, 'settings.remoteQuality')),
        _choice(
          context,
          label: _remoteQualityLabel(context, ui.remoteQuality),
          enabled: !ui.saving,
          onTap: () => _pickRemoteQuality(context, ui, vm),
        ),
        Text(
          folioT(context, 'settings.remoteQualityHint'),
          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
        ),
      ];

  List<Widget> _match(BuildContext context, SettingsUiState ui, SettingsViewModel vm) => [
        _label(folioT(context, 'settings.matchThreshold')),
        TextField(controller: vm.fields['matchAutoThreshold'], keyboardType: const TextInputType.numberWithOptions(decimal: true)),
        _label(folioT(context, 'settings.scanInterval')),
        TextField(controller: vm.fields['scanIntervalMinutes'], keyboardType: TextInputType.number),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(folioT(context, 'settings.watchLibrariesShort')),
          subtitle: Text(folioT(context, 'settings.watchLibrariesOffHint'), style: const TextStyle(color: FolioColors.inkMuted)),
          value: ui.watchEnabled,
          activeThumbColor: FolioColors.copper,
          onChanged: vm.setWatchEnabled,
        ),
      ];

  List<Widget> _worker(BuildContext context, SettingsViewModel vm) => [
        _label(folioT(context, 'settings.workerConcurrency')),
        TextField(controller: vm.fields['workerConcurrency'], keyboardType: TextInputType.number),
        _label(folioT(context, 'settings.pollIntervalMs')),
        TextField(controller: vm.fields['workerDelayMs'], keyboardType: TextInputType.number),
        _label(folioT(context, 'settings.maxAttempts')),
        TextField(controller: vm.fields['workerMaxAttempts'], keyboardType: TextInputType.number),
      ];

  List<Widget> _advanced(BuildContext context, SettingsUiState ui, SettingsViewModel vm) {
    return [
      _label(folioT(context, 'settings.tmdbUrl')),
      TextField(controller: vm.fields['tmdbBaseUrl']),
      _label(folioT(context, 'settings.tmdbRps')),
      TextField(
        controller: vm.fields['tmdbRequestsPerSecond'],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      _label(folioT(context, 'settings.omdbUrl')),
      TextField(controller: vm.fields['omdbBaseUrl']),
      _label(folioT(context, 'settings.omdbRps')),
      TextField(
        controller: vm.fields['omdbRequestsPerSecond'],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      _label(folioT(context, 'settings.tvdbUrl')),
      TextField(controller: vm.fields['tvdbBaseUrl']),
      _label(folioT(context, 'settings.tvdbRps')),
      TextField(
        controller: vm.fields['tvdbRequestsPerSecond'],
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      ),
      _label(folioT(context, 'settings.apiTimeout')),
      TextField(controller: vm.fields['httpTimeoutSeconds'], keyboardType: TextInputType.number),
    ];
  }

  Future<void> _pickTranscodeHw(BuildContext context, SettingsUiState ui, SettingsViewModel vm) async {
    if (ui.saving) return;
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: folioT(context, 'settings.transcodeHw'),
      hint: folioT(context, 'settings.transcodeHwHint'),
      selected: ui.transcodeHw,
      options: [
        for (final id in const ['auto', 'none', 'qsv', 'vaapi'])
          FolioSelectOption(value: id, label: _transcodeHwLabel(context, id)),
      ],
    );
    if (selected == null) return;
    vm.setTranscodeHw(selected);
  }

  Future<void> _pickRemoteQuality(BuildContext context, SettingsUiState ui, SettingsViewModel vm) async {
    if (ui.saving) return;
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: folioT(context, 'settings.remoteQuality'),
      hint: folioT(context, 'settings.remoteQualityHint'),
      selected: ui.remoteQuality,
      options: [
        for (final id in const ['original', 'auto', '2160p-20', '1080p-8', '720p-4', '480p-1.5'])
          FolioSelectOption(value: id, label: _remoteQualityLabel(context, id)),
      ],
    );
    if (selected == null) return;
    vm.setRemoteQuality(selected);
  }

  String _transcodeHwLabel(BuildContext context, String id) {
    return switch (id) {
      'none' => folioT(context, 'settings.transcodeHwNone'),
      'qsv' => folioT(context, 'settings.transcodeHwQsv'),
      'vaapi' => folioT(context, 'settings.transcodeHwVaapi'),
      _ => folioT(context, 'settings.transcodeHwAuto'),
    };
  }

  String _remoteQualityLabel(BuildContext context, String id) {
    return switch (id) {
      'auto' => folioT(context, 'player.qualityAuto'),
      '2160p-20' => folioT(context, 'player.quality2160'),
      '1080p-8' => folioT(context, 'player.quality1080'),
      '720p-4' => folioT(context, 'player.quality720'),
      '480p-1.5' => folioT(context, 'player.quality480'),
      _ => folioT(context, 'player.qualityOriginal'),
    };
  }

  Widget _choice(BuildContext context, {required String label, required bool enabled, required VoidCallback onTap}) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: InputDecorator(
          decoration: const InputDecoration(
            isDense: true,
            suffixIcon: Icon(Icons.chevron_right, color: FolioColors.inkFaint),
          ),
          child: Text(label, style: const TextStyle(color: FolioColors.ink, fontSize: 16, height: 1.25)),
        ),
      ),
    );
  }

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 4),
      child: Text(text, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13)),
    );
  }
}
