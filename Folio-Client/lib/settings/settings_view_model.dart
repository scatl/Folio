import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/settings/settings_ui_state.dart';

const settingsSecretMask = '********';

final settingsProvider = NotifierProvider.autoDispose<SettingsViewModel, SettingsUiState>(
  SettingsViewModel.new,
);

class SettingsViewModel extends Notifier<SettingsUiState> {
  final tmdbKey = TextEditingController();
  final omdbKey = TextEditingController();
  final tvdbKey = TextEditingController();
  final tvdbPin = TextEditingController();
  final opensubtitlesKey = TextEditingController();
  final fields = <String, TextEditingController>{};
  var _fetchingImageSizes = false;

  @override
  SettingsUiState build() {
    for (final key in const [
      'tmdbBaseUrl',
      'tmdbRequestsPerSecond',
      'omdbBaseUrl',
      'omdbRequestsPerSecond',
      'tvdbBaseUrl',
      'tvdbRequestsPerSecond',
      'httpTimeoutSeconds',
      'matchAutoThreshold',
      'workerDelayMs',
      'workerMaxAttempts',
      'workerConcurrency',
      'scanIntervalMinutes',
      'playbackIgnoreBelowSeconds',
      'playbackCompleteRemainingSeconds',
      'transcodeMaxVideo',
    ]) {
      fields[key] = TextEditingController();
    }
    ref.onDispose(() {
      tmdbKey.dispose();
      omdbKey.dispose();
      tvdbKey.dispose();
      tvdbPin.dispose();
      opensubtitlesKey.dispose();
      for (final controller in fields.values) {
        controller.dispose();
      }
    });
    Future.microtask(load);
    return const SettingsUiState();
  }

  void setWatchEnabled(bool value) => state = state.copyWith(watchEnabled: value);

  void setTranscodeHw(String value) => state = state.copyWith(transcodeHw: value);

  void setTranscodeVideoEnabled(bool value) => state = state.copyWith(transcodeVideoEnabled: value);

  void setRemoteQuality(String value) => state = state.copyWith(remoteQuality: value);

  void setTmdbLanguage(String value) => state = state.copyWith(tmdbLanguage: value);

  static const fallbackImageSizes = TmdbImageSizes(
    source: 'fallback',
    poster: ['w92', 'w154', 'w185', 'w342', 'w500', 'w780', 'original'],
    backdrop: ['w300', 'w780', 'w1280', 'original'],
    still: ['w92', 'w185', 'w300', 'original'],
    profile: ['w45', 'w185', 'h632', 'original'],
    logo: ['w45', 'w92', 'w154', 'w185', 'w300', 'w500', 'original'],
  );

  List<String> sizeOptionsForLocal(String kind, String current) {
    final base = (state.imageSizes ?? fallbackImageSizes).forKind(kind);
    if (current.isEmpty || base.contains(current)) return base;
    return [current, ...base];
  }

  bool isOrphanLocalSize(String kind, String current) {
    final base = (state.imageSizes ?? fallbackImageSizes).forKind(kind);
    return current.isNotEmpty && !base.contains(current);
  }

  Future<void> ensureImageSizeOptions() async {
    if (state.imageSizes != null || _fetchingImageSizes) return;
    _fetchingImageSizes = true;
    state = state.copyWith(imageSizesLoading: true);
    try {
      final data = await ref.read(apiClientProvider).get(
            ApiPath.settings.tmdbImageSizes,
            parser: jsonParser(TmdbImageSizes.fromJson),
          );
      if (!ref.mounted) return;
      state = state.copyWith(imageSizes: data, imageSizesLoading: false);
    } on ApiFailure {
      if (!ref.mounted) return;
      state = state.copyWith(imageSizes: fallbackImageSizes, imageSizesLoading: false);
    } finally {
      _fetchingImageSizes = false;
    }
  }

  Future<void> load() async {
    final keep = state.snapshot != null;
    state = state.copyWith(loading: !keep, error: null);
    try {
      final data = await ref.read(apiClientProvider).get(ApiPath.settings.root, parser: jsonParser(AppSettings.fromJson));
      if (!ref.mounted) return;
      _apply(data);
      state = state.copyWith(loading: false, snapshot: data);
    } on ApiFailure catch (failure) {
      if (!ref.mounted || await _unauthorized(failure)) return;
      state = state.copyWith(loading: false, error: failure.message);
    }
  }

  void _apply(AppSettings data) {
    _set('tmdbBaseUrl', data.tmdbBaseUrl);
    _set('tmdbRequestsPerSecond', _num(data.tmdbRequestsPerSecond));
    _set('omdbBaseUrl', data.omdbBaseUrl);
    _set('omdbRequestsPerSecond', _num(data.omdbRequestsPerSecond));
    _set('tvdbBaseUrl', data.tvdbBaseUrl);
    _set('tvdbRequestsPerSecond', _num(data.tvdbRequestsPerSecond));
    _set('httpTimeoutSeconds', '${data.httpTimeoutSeconds}');
    _set('matchAutoThreshold', _num(data.matchAutoThreshold));
    _set('workerDelayMs', '${data.workerDelayMs}');
    _set('workerMaxAttempts', '${data.workerMaxAttempts}');
    _set('workerConcurrency', '${data.workerConcurrency}');
    _set('scanIntervalMinutes', '${data.scanIntervalMinutes}');
    _set('playbackIgnoreBelowSeconds', '${data.playbackIgnoreBelowSeconds}');
    _set('playbackCompleteRemainingSeconds', '${data.playbackCompleteRemainingSeconds}');
    _set('transcodeMaxVideo', '${data.transcodeMaxVideo}');
    tmdbKey.text = data.tmdbApiKeyConfigured ? settingsSecretMask : '';
    omdbKey.text = data.omdbApiKeyConfigured ? settingsSecretMask : '';
    tvdbKey.text = data.tvdbApiKeyConfigured ? settingsSecretMask : '';
    tvdbPin.text = data.tvdbPinConfigured ? settingsSecretMask : '';
    opensubtitlesKey.text = data.opensubtitlesApiKeyConfigured ? settingsSecretMask : '';
    state = state.copyWith(
      watchEnabled: data.watchEnabled,
      transcodeHw: data.transcodeHw,
      transcodeVideoEnabled: data.transcodeVideoEnabled,
      remoteQuality: data.remoteQuality,
      tmdbLanguage: data.tmdbLanguage?.isNotEmpty == true ? data.tmdbLanguage! : 'zh-CN',
      snapshot: data,
    );
  }

  /// 返回要提示的文案。会话失效时返回 `null`。
  Future<String?> save() async {
    final snapshot = state.snapshot;
    if (snapshot == null) return null;
    state = state.copyWith(saving: true, error: null);
    final Map<String, dynamic> body;
    try {
      body = {
        'tmdbApiKey': _secret(tmdbKey.text, snapshot.tmdbApiKeyConfigured),
        if (state.languageEditable) 'tmdbLanguage': state.tmdbLanguage,
        'tmdbBaseUrl': fields['tmdbBaseUrl']!.text,
        'tmdbRequestsPerSecond': _double('tmdbRequestsPerSecond'),
        'omdbApiKey': _secret(omdbKey.text, snapshot.omdbApiKeyConfigured),
        'omdbBaseUrl': fields['omdbBaseUrl']!.text,
        'omdbRequestsPerSecond': _double('omdbRequestsPerSecond'),
        'tvdbEnabled': tvdbKey.text.trim().isNotEmpty,
        'tvdbApiKey': _secret(tvdbKey.text, snapshot.tvdbApiKeyConfigured),
        'tvdbPin': _secret(tvdbPin.text, snapshot.tvdbPinConfigured),
        'opensubtitlesApiKey': _secret(opensubtitlesKey.text, snapshot.opensubtitlesApiKeyConfigured),
        'tvdbBaseUrl': fields['tvdbBaseUrl']!.text,
        'tvdbRequestsPerSecond': _double('tvdbRequestsPerSecond'),
        'httpTimeoutSeconds': _int('httpTimeoutSeconds'),
        'matchAutoThreshold': _double('matchAutoThreshold'),
        'workerDelayMs': _int('workerDelayMs'),
        'workerMaxAttempts': _int('workerMaxAttempts'),
        'workerConcurrency': _int('workerConcurrency'),
        'scanIntervalMinutes': _int('scanIntervalMinutes'),
        'watchEnabled': state.watchEnabled,
        'playbackIgnoreBelowSeconds': _int('playbackIgnoreBelowSeconds'),
        'playbackCompleteRemainingSeconds': _int('playbackCompleteRemainingSeconds'),
        'transcodeHw': state.transcodeHw,
        'transcodeMaxVideo': _int('transcodeMaxVideo'),
        'transcodeVideoEnabled': state.transcodeVideoEnabled,
        'remoteQuality': state.remoteQuality,
      };
    } on FormatException {
      state = state.copyWith(saving: false);
      return 'common.checkNumberFormat';
    }
    try {
      final updated = await ref.read(apiClientProvider).put(
            ApiPath.settings.root,
            data: body,
            parser: jsonParser(AppSettings.fromJson),
          );
      if (!ref.mounted) return null;
      _apply(updated);
      final language = updated.tmdbLanguage;
      if (language != null && language.isNotEmpty) {
        ref.read(sessionProvider.notifier).finishSetup(language);
      }
      state = state.copyWith(saving: false, error: null, snapshot: updated);
      return 'common.saved';
    } on ApiFailure catch (failure) {
      if (!ref.mounted || await _unauthorized(failure)) return null;
      state = state.copyWith(saving: false);
      return failure.message;
    }
  }

  void selectMask(TextEditingController controller) {
    if (controller.text == settingsSecretMask) {
      controller.selection = TextSelection(baseOffset: 0, extentOffset: controller.text.length);
    }
  }

  String? _secret(String typed, bool configured) {
    final value = typed.trim();
    if (value == settingsSecretMask) return null;
    if (value.isEmpty) return configured ? '' : null;
    return value;
  }

  void _set(String key, String value) => fields[key]!.text = value;

  String _num(double value) => value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toString();

  double _double(String key) => double.parse(fields[key]!.text.trim());

  int _int(String key) => int.parse(fields[key]!.text.trim());

  Future<bool> _unauthorized(ApiFailure failure) async {
    if (!failure.unauthorized) return false;
    await ref.read(sessionProvider.notifier).signOut();
    return true;
  }
}
