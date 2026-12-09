import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:go_router/go_router.dart';

class AccountSecurityHubPage extends ConsumerWidget {
  const AccountSecurityHubPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    final entries = [
      _Entry('users', folioTranslate('account.users'), folioTranslate('account.hubUsersSub'), Icons.manage_accounts_outlined),
      _Entry('devices', folioTranslate('account.devices'), folioTranslate('account.hubDevicesSub'), Icons.devices_outlined),
      _Entry('login-logs', folioTranslate('account.loginLogs'), folioTranslate('account.hubLoginLogsSub'), Icons.history),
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
                    Expanded(child: Text(folioTranslate('account.securityAria'), style: folioDisplay(size: 22, weight: FontWeight.w400))),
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
                      subtitle: Text(
                        entry.subtitle,
                        style: const TextStyle(color: FolioColors.inkMuted, fontSize: 12),
                      ),
                      trailing: const Icon(Icons.chevron_right, color: FolioColors.inkFaint),
                      onTap: () => context.push('/settings/account/${entry.id}'),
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

class _Entry {
  const _Entry(this.id, this.title, this.subtitle, this.icon);

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
}
