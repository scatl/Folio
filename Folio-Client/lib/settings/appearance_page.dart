import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/api/api_path.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/http/api_client.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/util/adult_content.dart';
import 'package:folio/util/ui_locale.dart';
import 'package:folio/wall/wall_page_view_model.dart';
import 'package:folio/widget/dialog/select_dialog.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';

class AppearancePage extends ConsumerWidget {
  const AppearancePage({super.key});

  static const _followSystem = '';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i18n = ref.watch(folioI18nProvider);
    final session = ref.watch(sessionProvider);
    final preference = session.uiLocale.isEmpty ? null : session.uiLocale;
    final display = preference == null
        ? i18n.t('common.followSystem')
        : uiLocaleLabel(preference);
    final adultMode = normalizeAdultContent(session.adultContent);
    final adultDisplay = switch (adultMode) {
      adultContentBlur => i18n.t('settings.adultContentBlur'),
      adultContentHide => i18n.t('settings.adultContentHide'),
      _ => i18n.t('settings.adultContentShow'),
    };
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
                    Expanded(child: Text(i18n.t('settings.appearance'), style: folioDisplay(size: 22, weight: FontWeight.w400))),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                  children: [
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      horizontalTitleGap: 14,
                      minLeadingWidth: 36,
                      leading: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0x1AD4A574),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.translate, size: 20, color: FolioColors.copper),
                      ),
                      title: Text(i18n.t('settings.uiLanguage')),
                      subtitle: Text(
                        display,
                        style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right, color: FolioColors.inkFaint),
                      onTap: () => _pickUiLocale(context, ref, preference),
                    ),
                    const Divider(color: FolioColors.line, height: 1, indent: 70, endIndent: 20),
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      horizontalTitleGap: 14,
                      minLeadingWidth: 36,
                      leading: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: const Color(0x1AD4A574),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.visibility_outlined, size: 20, color: FolioColors.copper),
                      ),
                      title: Text(i18n.t('settings.adultContent')),
                      subtitle: Text(
                        adultDisplay,
                        style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right, color: FolioColors.inkFaint),
                      onTap: () => _pickAdultContent(context, ref, adultMode),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _pickUiLocale(BuildContext context, WidgetRef ref, String? current) async {
    final i18n = ref.read(folioI18nProvider);
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: i18n.t('settings.uiLanguage'),
      selected: current ?? _followSystem,
      options: [
        FolioSelectOption(value: _followSystem, label: i18n.t('common.followSystem')),
        for (final item in uiLocaleChoices) FolioSelectOption(value: item.$1, label: item.$2),
      ],
    );
    if (!context.mounted || selected == null) return;
    final next = selected.isEmpty ? null : selected;
    if (next == current) return;
    try {
      final user = await ref.read(apiClientProvider).put(
            ApiPath.auth.uiLocale,
            data: {'uiLocale': next},
            parser: jsonParser(AuthUser.fromJson),
          );
      ref.read(sessionProvider.notifier).setUiLocale(user.uiLocale);
      await ref.read(folioI18nProvider.notifier).applyPreference(user.uiLocale);
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(ref.read(folioI18nProvider).t('settings.saved'))));
    } on ApiFailure catch (failure) {
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _pickAdultContent(BuildContext context, WidgetRef ref, String current) async {
    final i18n = ref.read(folioI18nProvider);
    final selected = await FolioSelectDialog.show<String>(
      context,
      title: i18n.t('settings.adultContent'),
      selected: current,
      options: [
        FolioSelectOption(value: adultContentShow, label: i18n.t('settings.adultContentShow')),
        FolioSelectOption(value: adultContentBlur, label: i18n.t('settings.adultContentBlur')),
        FolioSelectOption(value: adultContentHide, label: i18n.t('settings.adultContentHide')),
      ],
    );
    if (!context.mounted || selected == null) return;
    final next = normalizeAdultContent(selected);
    if (next == current) return;
    try {
      final user = await ref.read(apiClientProvider).put(
            ApiPath.auth.adultContent,
            data: {'adultContent': next},
            parser: jsonParser(AuthUser.fromJson),
          );
      ref.read(sessionProvider.notifier).setAdultContent(normalizeAdultContent(user.adultContent));
      // Hide/show changes listing membership; refresh cached wall data.
      unawaited(ref.read(wallPageProvider.notifier).refresh());
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(ref.read(folioI18nProvider).t('settings.saved'))));
    } on ApiFailure catch (failure) {
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }
}
