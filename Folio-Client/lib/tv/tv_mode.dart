import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _forceKey = 'force_tv_ui';

class TvModeState {
  const TvModeState({
    required this.ready,
    required this.hardwareTv,
    required this.forceTvUi,
  });

  final bool ready;
  final bool hardwareTv;
  final bool forceTvUi;

  bool get enabled => hardwareTv || forceTvUi;
}

final tvModeProvider = NotifierProvider<TvModeNotifier, TvModeState>(TvModeNotifier.new);

class TvModeNotifier extends Notifier<TvModeState> {
  @override
  TvModeState build() {
    Future.microtask(_load);
    return const TvModeState(ready: false, hardwareTv: false, forceTvUi: false);
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final force = prefs.getBool(_forceKey) ?? false;
    final hardware = await _detectHardwareTv();
    if (!ref.mounted) return;
    state = TvModeState(ready: true, hardwareTv: hardware, forceTvUi: force);
    await _applyChrome(state.enabled && hardware);
  }

  Future<bool> toggleForce() async {
    final next = !state.forceTvUi;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_forceKey, next);
    if (!ref.mounted) return next;
    state = TvModeState(ready: true, hardwareTv: state.hardwareTv, forceTvUi: next);
    await _applyChrome(state.hardwareTv);
    return next;
  }

  Future<void> _applyChrome(bool lockLandscape) async {
    if (kIsWeb) return;
    if (lockLandscape) {
      await SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }
}

Future<bool> _detectHardwareTv() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    final info = await DeviceInfoPlugin().androidInfo;
    return info.systemFeatures.contains('android.software.leanback');
  } catch (_) {
    return false;
  }
}

bool tvUiEnabled(BuildContext context) {
  try {
    return ProviderScope.containerOf(context, listen: false).read(tvModeProvider).enabled;
  } catch (_) {
    return false;
  }
}

Future<void> toggleForceTvUi(BuildContext context, WidgetRef ref) async {
  final on = await ref.read(tvModeProvider.notifier).toggleForce();
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(folioT(context, on ? 'tv.forceOn' : 'tv.forceOff'))),
  );
}

EdgeInsets tvOverscan(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  final pad = MediaQuery.paddingOf(context);
  final extra = (size.shortestSide * 0.05).clamp(24.0, 48.0);
  return pad + EdgeInsets.all(extra);
}
