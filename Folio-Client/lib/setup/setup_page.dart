import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/settings/backup_page.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/scrape_language.dart';
import 'package:folio/util/ui_locale.dart';
import 'package:folio/widget/dialog/select_dialog.dart';
import 'package:folio/widget/folio_flow_light.dart';
import 'package:folio/widget/folio_widgets.dart';

class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  static const _followSystem = '';

  final _tmdbKey = TextEditingController();
  final _omdbKey = TextEditingController();
  final _tvdbKey = TextEditingController();
  final _tvdbPin = TextEditingController();
  late String _uiLanguage;
  late String _language;
  var _step = 0;
  var _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // First-run wizard defaults to follow system.
    _uiLanguage = _followSystem;
    _language = systemUiLocale();
    Future.microtask(() async {
      await ref.read(folioI18nProvider.notifier).applyPreference(null);
      if (!mounted) return;
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tmdbKey.dispose();
    _omdbKey.dispose();
    _tvdbKey.dispose();
    _tvdbPin.dispose();
    super.dispose();
  }

  String _t(String key) => ref.read(folioI18nProvider).t(key);

  /// Scrape language default: fixed UI locale, or system when UI follows system.
  String _defaultScrapeLanguage(String? uiPreference) => uiPreference ?? systemUiLocale();

  Future<void> _pickUiLanguage() async {
    if (_saving) return;
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: _t('setup.uiLanguageLabel'),
      hint: _t('setup.uiLanguageHint'),
      selected: _uiLanguage,
      options: [
        FolioSelectOption(value: _followSystem, label: _t('common.followSystem')),
        for (final item in uiLocaleChoices) FolioSelectOption(value: item.$1, label: item.$2),
      ],
    );
    if (!mounted || selected == null) return;
    final preference = selected.isEmpty ? null : selected;
    setState(() {
      _uiLanguage = selected;
      _language = _defaultScrapeLanguage(preference);
      _error = null;
    });
    try {
      await ref.read(folioI18nProvider.notifier).applyPreference(preference);
      final user = await ref.read(apiClientProvider).put(
            ApiPath.auth.uiLocale,
            data: {'uiLocale': preference},
            parser: jsonParser(AuthUser.fromJson),
          );
      ref.read(sessionProvider.notifier).setUiLocale(user.uiLocale);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    }
  }

  Future<void> _pickLanguage() async {
    if (_saving) return;
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: _t('setup.scrapeLanguageLabel'),
      hint: _t('setup.scrapeLanguageHint'),
      selected: _language,
      options: [
        for (final item in scrapeLanguageChoices) FolioSelectOption(value: item.$1, label: item.$2),
      ],
    );
    if (!mounted || selected == null) return;
    setState(() => _language = selected);
  }

  Future<void> _goNext() async {
    if (_step >= 3 || _saving) return;
    if (_step == 1) {
      // Persist preference even if the picker was never opened (default = follow system).
      final preference = _uiLanguage.isEmpty ? null : _uiLanguage;
      // Keep scrape default aligned with UI follow-system / fixed choice.
      _language = _defaultScrapeLanguage(preference);
      final current = ref.read(sessionProvider).uiLocale;
      final saved = current.isEmpty ? null : current;
      if (saved != preference) {
        try {
          await ref.read(folioI18nProvider.notifier).applyPreference(preference);
          final user = await ref.read(apiClientProvider).put(
                ApiPath.auth.uiLocale,
                data: {'uiLocale': preference},
                parser: jsonParser(AuthUser.fromJson),
              );
          ref.read(sessionProvider.notifier).setUiLocale(user.uiLocale);
        } on ApiFailure catch (failure) {
          if (!mounted) return;
          setState(() => _error = failure.message);
          return;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _step += 1;
      _error = null;
    });
  }

  void _goBack() {
    if (_saving || _step <= 0) return;
    setState(() {
      _step = _step == 1 ? 0 : _step - 1;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final key = _tmdbKey.text.trim();
    if (key.isEmpty || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final saved = await ref.read(apiClientProvider).post(
            ApiPath.settings.setup,
            data: {
              'tmdbApiKey': key,
              'tmdbLanguage': _language,
              'omdbApiKey': _omdbKey.text.trim().isEmpty ? null : _omdbKey.text.trim(),
              'tvdbApiKey': _tvdbKey.text.trim().isEmpty ? null : _tvdbKey.text.trim(),
              'tvdbPin': _tvdbPin.text.trim().isEmpty ? null : _tvdbPin.text.trim(),
            },
            parser: jsonParser(AppSettings.fromJson),
          );
      if (!mounted) return;
      final language = saved.tmdbLanguage;
      if (language == null || language.isEmpty) {
        setState(() => _error = _t('settings.saveFailed'));
        return;
      }
      ref.read(sessionProvider.notifier).finishSetup(language);
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      setState(() => _error = failure.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _stepNode(int index, String label) {
    final active = _step == index;
    final done = _step > index;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 280);
    final color = done
        ? FolioColors.teal
        : active
            ? FolioColors.copper
            : FolioColors.inkFaint;
    final fill = done
        ? FolioColors.teal.withValues(alpha: 0.16)
        : active
            ? FolioColors.copperSoft
            : Colors.transparent;
    final border = done
        ? FolioColors.teal.withValues(alpha: 0.55)
        : active
            ? FolioColors.copper.withValues(alpha: 0.7)
            : FolioColors.lineStrong;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          width: 26,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: Border.all(color: border),
          ),
          child: AnimatedDefaultTextStyle(
            duration: duration,
            curve: Curves.easeOutCubic,
            style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700),
            child: Text('$index'),
          ),
        ),
        const SizedBox(height: 6),
        AnimatedDefaultTextStyle(
          duration: duration,
          curve: Curves.easeOutCubic,
          style: TextStyle(
            color: active || done ? FolioColors.ink : FolioColors.inkFaint,
            fontSize: 11,
            fontWeight: FontWeight.w600,
            height: 1.25,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _stepRail(bool done) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 320);
    return Expanded(
      child: Padding(
        // Align the connector with the center of the 26px step circle.
        padding: const EdgeInsets.fromLTRB(6, 12.5, 6, 0),
        child: SizedBox(
          height: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                alignment: Alignment.centerLeft,
                children: [
                  Container(
                    width: constraints.maxWidth,
                    height: 1,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      color: FolioColors.lineStrong,
                    ),
                  ),
                  AnimatedContainer(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    width: done ? constraints.maxWidth : 0,
                    height: 1,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      gradient: const LinearGradient(
                        colors: [
                          Color(0xBF5FB3A8),
                          Color(0x8CD4A574),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _uiLanguageStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t('setup.uiLanguageLede'),
          style: const TextStyle(color: FolioColors.inkMuted, height: 1.5),
        ),
        const SizedBox(height: 20),
        Text(_t('setup.uiLanguageLabel'), style: const TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _saving ? null : _pickUiLanguage,
            child: InputDecorator(
              decoration: const InputDecoration(
                isDense: true,
                suffixIcon: Icon(Icons.chevron_right, color: FolioColors.inkFaint),
              ),
              child: Text(
                _uiLanguage.isEmpty ? _t('common.followSystem') : uiLocaleLabel(_uiLanguage),
                style: const TextStyle(color: FolioColors.ink, fontSize: 16, height: 1.25),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _t('setup.uiLanguageHint'),
          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
        ),
        if (_error != null && _step == 1) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: FolioColors.copper)),
        ],
        const SizedBox(height: 24),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton(
            onPressed: _goNext,
            child: Text(_t('common.next')),
          ),
        ),
      ],
    );
  }

  Widget _languageStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t('setup.scrapeLanguageLede'),
          style: const TextStyle(color: FolioColors.inkMuted, height: 1.5),
        ),
        const SizedBox(height: 20),
        Text(_t('setup.scrapeLanguageLabel'), style: const TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _saving ? null : _pickLanguage,
            child: InputDecorator(
              decoration: const InputDecoration(
                isDense: true,
                suffixIcon: Icon(Icons.chevron_right, color: FolioColors.inkFaint),
              ),
              child: Text(
                scrapeLanguageLabel(_language),
                style: const TextStyle(color: FolioColors.ink, fontSize: 16, height: 1.25),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _t('setup.scrapeLanguageHint'),
          style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12, height: 1.4),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            _ghostButton(label: _t('common.back'), onPressed: _goBack),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: _goNext,
              child: Text(_t('common.next')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _keysStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _t('setup.apiKeysLede'),
          style: const TextStyle(color: FolioColors.inkMuted, height: 1.5),
        ),
        const SizedBox(height: 20),
        Text(_t('setup.tmdbKey'), style: const TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _tmdbKey,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: InputDecoration(hintText: _t('setup.tmdbKeyHint')),
        ),
        const SizedBox(height: 16),
        Text(_t('setup.omdbKey'), style: const TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _omdbKey,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: InputDecoration(hintText: _t('setup.omdbKeyHint')),
        ),
        const SizedBox(height: 16),
        Text(_t('setup.tvdbKey'), style: const TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _tvdbKey,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: InputDecoration(hintText: _t('setup.tvdbKeyHint')),
        ),
        const SizedBox(height: 16),
        Text(_t('setup.tvdbPin'), style: const TextStyle(color: FolioColors.inkMuted)),
        const SizedBox(height: 6),
        TextField(
          controller: _tvdbPin,
          autocorrect: false,
          style: const TextStyle(color: FolioColors.ink),
          decoration: InputDecoration(hintText: _t('setup.tvdbPinHint')),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: FolioColors.copper)),
        ],
        const SizedBox(height: 24),
        Row(
          children: [
            _ghostButton(label: _t('common.back'), onPressed: _saving ? null : _goBack),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: Text(_saving ? _t('setup.validating') : _t('setup.finish')),
            ),
          ],
        ),
      ],
    );
  }

  Widget _ghostButton({required String label, required VoidCallback? onPressed}) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: FolioColors.inkMuted,
        side: const BorderSide(color: FolioColors.lineStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      ),
      child: Text(label),
    );
  }

  Widget _choiceStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(_t('setup.choiceLede'), style: const TextStyle(color: FolioColors.inkMuted, height: 1.5)),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => setState(() {
                  _step = 4;
                  _error = null;
                }),
                child: Text(_t('setup.restoreChoice')),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _ghostButton(
                label: _t('setup.freshChoice'),
                onPressed: () => setState(() {
                  _step = 1;
                  _error = null;
                }),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _stepBody() {
    switch (_step) {
      case 0:
        return _choiceStep();
      case 1:
        return _uiLanguageStep();
      case 2:
        return _languageStep();
      case 4:
        return BackupRestoreForm(
          onCancel: () => setState(() {
            _step = 0;
            _error = null;
          }),
          onDone: (relogin) => finishBackupRestore(context, ref, relogin),
        );
      default:
        return _keysStep();
    }
  }

  Widget _contentCard(Widget child) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xC70C0F14),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: FolioColors.lineStrong),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 40,
            offset: Offset(0, 18),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final admin = ref.watch(sessionProvider).isAdmin;
    ref.watch(folioI18nProvider);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          children: [
            const Positioned.fill(child: FolioFlowLight()),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                    children: [
                      Text(
                        _t('common.appName').toUpperCase(),
                        style: const TextStyle(
                          color: FolioColors.copper,
                          letterSpacing: 2.4,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _t('setup.title'),
                        style: const TextStyle(color: FolioColors.ink, fontSize: 28, fontWeight: FontWeight.w700),
                      ),
                      if (!admin) ...[
                        const SizedBox(height: 16),
                        _contentCard(
                          Text(
                            _t('setup.waitingAdmin'),
                            style: const TextStyle(color: FolioColors.inkMuted, height: 1.5),
                          ),
                        ),
                      ] else ...[
                        if (_step > 0 && _step < 4) ...[
                          const SizedBox(height: 18),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: _stepNode(1, _t('setup.stepUiLanguage'))),
                              _stepRail(_step > 1),
                              Expanded(child: _stepNode(2, _t('setup.stepScrapeLanguage'))),
                              _stepRail(_step > 2),
                              Expanded(child: _stepNode(3, _t('setup.stepApiKeys'))),
                            ],
                          ),
                        ],
                        const SizedBox(height: 16),
                        AnimatedSize(
                          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topCenter,
                          child: KeyedSubtree(
                            key: ValueKey(_step),
                            child: _contentCard(_stepBody()),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
