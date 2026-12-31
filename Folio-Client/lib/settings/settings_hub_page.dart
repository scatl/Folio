import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/i18n/keys.generated.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';

class SettingsHubPage extends ConsumerWidget {
  const SettingsHubPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    final admin = ref.watch(sessionProvider.select((session) => session.isAdmin));
    final entries = <_SettingsEntry>[
      _SettingsEntry('appearance', folioT(context, 'settings.appearance'), folioT(context, 'settings.hubAppearanceSub'), Icons.palette_outlined),
      _SettingsEntry('account', folioT(context, 'account.security'), folioT(context, 'settings.hubAccountSub'), Icons.shield_outlined),
      _SettingsEntry('images', folioT(context, 'settings.images'), folioT(context, 'settings.hubImagesSub'), Icons.image_outlined),
      if (admin) ...[
        _SettingsEntry('source', folioT(context, 'settings.source'), folioT(context, 'settings.hubSourceSub'), Icons.cloud_outlined),
        _SettingsEntry('playback', folioT(context, 'settings.playback'), folioT(context, 'settings.hubPlaybackSub'), Icons.play_circle_outline),
        _SettingsEntry('match', folioT(context, 'settings.match'), folioT(context, 'settings.hubMatchSub'), Icons.manage_search),
        _SettingsEntry('worker', folioT(context, 'settings.worker'), folioT(context, 'settings.hubWorkerSub'), Icons.bolt_outlined),
        _SettingsEntry('advanced', folioT(context, 'settings.advanced'), folioT(context, 'settings.hubAdvancedSub'), Icons.tune),
        _SettingsEntry('backup', folioT(context, 'settings.backup'), folioT(context, 'settings.hubBackupSub'), Icons.archive_outlined),
        _SettingsEntry('logs', folioT(context, 'nav.logs'), folioT(context, 'settings.hubLogsSub'), Icons.article_outlined, path: RouterPath.logs),
        _SettingsEntry('resources', folioT(context, I18nKeys.navResources), folioT(context, 'settings.hubResourcesSub'), Icons.monitor_heart_outlined, path: RouterPath.resources),
      ],
    ];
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
                    Expanded(child: Text(folioT(context, I18nKeys.settingsTitle), style: folioDisplay(size: 22, weight: FontWeight.w400))),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(0, 8, 0, 24),
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const Divider(
                    color: FolioColors.line,
                    height: 1,
                    indent: 70,
                    endIndent: 20,
                  ),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return ListTile(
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
                        child: Icon(entry.icon, size: 20, color: FolioColors.copper),
                      ),
                      title: Text(entry.title),
                      subtitle: Text(entry.subtitle, style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right, color: FolioColors.inkFaint),
                      onTap: () => context.push(entry.path ?? '/settings/${entry.id}'),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsEntry {
  const _SettingsEntry(this.id, this.title, this.subtitle, this.icon, {this.path});

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
  final String? path;
}
