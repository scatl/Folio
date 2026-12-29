import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:folio/i18n/folio_i18n.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/tv/tv_focus.dart';
import 'package:folio/tv/tv_mode.dart';
import 'package:folio/widget/folio_widgets.dart';
import 'package:material_ui/material_ui.dart';

class TvSetupPage extends ConsumerWidget {
  const TvSetupPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(folioI18nProvider);
    return FolioBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Padding(
          padding: tvOverscan(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(folioT(context, 'tv.setupTitle'), style: folioDisplay(size: 36, weight: FontWeight.w500)),
              const SizedBox(height: 16),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Text(
                  folioT(context, 'tv.setupBody'),
                  style: const TextStyle(color: FolioColors.inkMuted, height: 1.5, fontSize: 18),
                ),
              ),
              const SizedBox(height: 28),
              TvFocus(
                autofocus: true,
                onPressed: () => ref.read(sessionProvider.notifier).signOut(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                  decoration: BoxDecoration(
                    color: FolioColors.copper,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    folioT(context, 'tv.signOut'),
                    style: const TextStyle(color: Color(0xFF1A1208), fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
