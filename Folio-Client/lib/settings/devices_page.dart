import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/settings/auth_security_models.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/dialog/confirm_dialog.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:folio/i18n/folio_i18n.dart';

final devicesProvider = NotifierProvider.autoDispose<DevicesViewModel, DevicesState>(
  DevicesViewModel.new,
);

class DevicesState {
  const DevicesState({
    this.loading = true,
    this.items = const [],
    this.error,
  });

  final bool loading;
  final List<AuthDevice> items;
  final String? error;

  DevicesState copyWith({
    bool? loading,
    List<AuthDevice>? items,
    Object? error = _keep,
  }) {
    return DevicesState(
      loading: loading ?? this.loading,
      items: items ?? this.items,
      error: error == _keep ? this.error : error as String?,
    );
  }
}

const _keep = Object();

class DevicesViewModel extends Notifier<DevicesState> {
  @override
  DevicesState build() {
    Future.microtask(load);
    return const DevicesState();
  }

  Future<void> load() async {
    final keep = state.items.isNotEmpty;
    state = state.copyWith(loading: !keep, error: null);
    try {
      final items = await ref.read(apiClientProvider).get(
            ApiPath.auth.devices,
            parser: listParser(AuthDevice.fromJson),
          );
      if (!ref.mounted) return;
      state = state.copyWith(loading: false, items: items);
    } on ApiFailure catch (failure) {
      if (!ref.mounted) return;
      if (failure.unauthorized) {
        await ref.read(sessionProvider.notifier).signOut();
        return;
      }
      state = state.copyWith(loading: false, error: failure.message);
    }
  }

  Future<String?> revoke(AuthDevice device) async {
    try {
      final result = await ref.read(apiClientProvider).delete<Map<String, dynamic>>(
            ApiPath.auth.device(device.id),
            parser: (data) => Map<String, dynamic>.from(data as Map),
          );
      if (!ref.mounted) return null;
      if (result['current'] == true) {
        await ref.read(sessionProvider.notifier).signOut();
        return 'devices.revokedCurrent';
      }
      await load();
      return 'account.deviceRevoked';
    } on ApiFailure catch (failure) {
      if (!ref.mounted) return null;
      if (failure.unauthorized) {
        await ref.read(sessionProvider.notifier).signOut();
        return null;
      }
      return failure.message;
    }
  }
}

class DevicesPage extends ConsumerWidget {
  const DevicesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    final ui = ref.watch(devicesProvider);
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
                    Expanded(child: Text(folioTranslate('account.devices'), style: folioDisplay(size: 22, weight: FontWeight.w400))),
                  ],
                ),
              ),
              Expanded(child: _body(context, ref, ui)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, WidgetRef ref, DevicesState ui) {
    if (ui.loading && ui.items.isEmpty) {
      return Center(child: FolioLoading(label: folioTranslate('devices.loading')));
    }
    if (ui.error != null && ui.items.isEmpty) {
      return EmptyHint(
        title: folioTranslate('devices.loadTitle'),
        body: ui.error!,
        error: true,
        action: EmptyHintAction(label: folioTranslate('common.retry'), onPressed: () => ref.read(devicesProvider.notifier).load()),
      );
    }
    final active = ui.items.where((item) => !item.revoked).toList();
    if (active.isEmpty) {
      return EmptyHint(title: folioTranslate('devices.emptyTitle'), body: folioTranslate('devices.emptyHint'));
    }
    return RefreshIndicator(
      color: FolioColors.copper,
      backgroundColor: FolioColors.bgSoft,
      onRefresh: () => ref.read(devicesProvider.notifier).load(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        itemCount: active.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final device = active[index];
          return DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FolioColors.lineStrong),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                device.name,
                                style: const TextStyle(color: FolioColors.ink, fontWeight: FontWeight.w600),
                              ),
                            ),
                            if (device.current) ...[
                              SizedBox(width: 8),
                              Text(folioTranslate('devices.thisDevice'), style: TextStyle(color: FolioColors.copper, fontSize: 12)),
                            ],
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${platformLabel(device.platform)} · ${formatLastSeen(device.lastSeenAt)}',
                          style: const TextStyle(color: FolioColors.inkMuted, fontSize: 13, height: 1.35),
                        ),
                        if (device.deviceId.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'ID ${device.deviceId}',
                            style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12),
                          ),
                        ],
                        if (device.lastIp != null && device.lastIp!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'IP ${device.lastIp}',
                            style: const TextStyle(color: FolioColors.inkFaint, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => _revoke(context, ref, device),
                    style: TextButton.styleFrom(foregroundColor: FolioColors.danger),
                    child: Text(folioTranslate('devices.revoke')),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref, AuthDevice device) async {
    final ok = await ConfirmDialog.show(
      context,
      title: device.current ? folioTranslate('account.revokeCurrentTitle') : folioTranslate('account.revokeNamedTitle', {'name': device.name}),
      message: device.current ? folioTranslate('account.revokeCurrentMessage') : folioTranslate('account.revokeOtherMessage'),
      confirmText: folioTranslate('account.revoke'),
      destructive: true,
    );
    if (ok != true || !context.mounted) return;
    final message = await ref.read(devicesProvider.notifier).revoke(device);
    if (message == null || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }
}
