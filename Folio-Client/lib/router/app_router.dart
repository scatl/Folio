import 'package:material_ui/material_ui.dart';
import 'package:folio/login/login_page.dart';
import 'package:folio/logs/logs_page.dart';
import 'package:folio/router/router_path.dart';
import 'package:folio/session/session_view_model.dart';
import 'package:folio/setup/setup_page.dart';
import 'package:folio/tv/tv_home_page.dart';
import 'package:folio/tv/tv_login_page.dart';
import 'package:folio/tv/tv_mode.dart';
import 'package:folio/tv/tv_setup_page.dart';
import 'package:folio/tv/tv_work_page.dart';
import 'package:folio/settings/account_security_hub_page.dart';
import 'package:folio/settings/account_settings_page.dart';
import 'package:folio/settings/appearance_page.dart';
import 'package:folio/settings/devices_page.dart';
import 'package:folio/settings/login_logs_page.dart';
import 'package:folio/settings/image_source_page.dart';
import 'package:folio/settings/backup_page.dart';
import 'package:folio/settings/settings_hub_page.dart';
import 'package:folio/settings/settings_page.dart';
import 'package:folio/tasks/manual_match_page.dart';
import 'package:folio/tasks/tasks_page.dart';
import 'package:folio/theme/folio_theme.dart';
import 'package:folio/api/entity/models.dart';
import 'package:folio/wall/create_library_page.dart';
import 'package:folio/wall/edit_library_page.dart';
import 'package:folio/wall/wall_page.dart';
import 'package:folio/work/collection_page.dart';
import 'package:folio/work/episode_page.dart';
import 'package:folio/work/person_page.dart';
import 'package:folio/work/season_page.dart';
import 'package:folio/work/playlist_page.dart';
import 'package:folio/work/work_external_page.dart';
import 'package:folio/work/work_page.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);
  return GoRouter(
    initialLocation: RouterPath.splash,
    refreshListenable: refresh,
    redirect: (context, state) {
      final session = ref.read(sessionProvider);
      final tv = ref.read(tvModeProvider);
      final location = state.matchedLocation;
      if (session.bootstrapping || !tv.ready) {
        return location == RouterPath.splash ? null : RouterPath.splash;
      }
      if (!session.signedIn) {
        return location == RouterPath.login ? null : RouterPath.login;
      }
      if (session.profileReady && !session.setupComplete) {
        return location == RouterPath.setup ? null : RouterPath.setup;
      }
      if (location == RouterPath.login || location == RouterPath.splash) {
        return RouterPath.home;
      }
      if (session.profileReady && session.setupComplete && location == RouterPath.setup) {
        return RouterPath.home;
      }
      if (tv.enabled) {
        if (location == RouterPath.logs ||
            location == RouterPath.tasks ||
            location == RouterPath.createLibrary ||
            location.startsWith('/settings') ||
            location.startsWith('/playlists/') ||
            location.startsWith('/collections/') ||
            location.startsWith('/people/') ||
            location.endsWith('/edit') ||
            location.contains('/match')) {
          return RouterPath.home;
        }
      }
      // 首页的 auth/me 还没回来时先按普通用户，不要因此把深链踢走。
      if (session.profileReady && !session.isAdmin) {
        if (location == RouterPath.logs ||
            location == RouterPath.tasks ||
            location == RouterPath.createLibrary ||
            location.endsWith('/edit') ||
            location.contains('/match')) {
          return RouterPath.home;
        }
        if (location.startsWith('/settings/') &&
            location != '/settings/appearance' &&
            location != '/settings/account' &&
            location != '/settings/images' &&
            !location.startsWith('/settings/account/')) {
          return RouterPath.settings;
        }
      }
      return null;
    },
    routes: [
      GoRoute(
        path: RouterPath.splash,
        builder: (context, state) => const _SplashPage(),
      ),
      GoRoute(
        path: RouterPath.login,
        builder: (context, state) => const _TvGate(tv: TvLoginPage(), phone: LoginPage()),
      ),
      GoRoute(
        path: RouterPath.setup,
        builder: (context, state) => const _TvGate(tv: TvSetupPage(), phone: SetupPage()),
      ),
      GoRoute(
        path: RouterPath.home,
        builder: (context, state) => const _TvGate(tv: TvHomePage(), phone: WallPage()),
      ),
      GoRoute(
        path: RouterPath.createLibrary,
        builder: (context, state) => const CreateLibraryPage(),
      ),
      GoRoute(
        path: '/libraries/:id/edit',
        builder: (context, state) {
          final library = state.extra is MediaLibrary ? state.extra as MediaLibrary : null;
          if (library == null) {
            return WallPage(libraryId: _pathId(state, 'id'));
          }
          return EditLibraryPage(library: library);
        },
      ),
      GoRoute(
        path: '/libraries/:id',
        builder: (context, state) => _TvGate(
          tv: const TvHomePage(),
          phone: WallPage(libraryId: _pathId(state, 'id')),
        ),
      ),
      GoRoute(
        path: RouterPath.settings,
        builder: (context, state) => const SettingsHubPage(),
        routes: [
          GoRoute(
            path: 'appearance',
            builder: (context, state) => const AppearancePage(),
          ),
          GoRoute(
            path: 'account',
            builder: (context, state) => const AccountSecurityHubPage(),
            routes: [
              GoRoute(
                path: 'users',
                builder: (context, state) => const AccountSettingsPage(),
              ),
              GoRoute(
                path: 'devices',
                builder: (context, state) => const DevicesPage(),
              ),
              GoRoute(
                path: 'login-logs',
                builder: (context, state) => const LoginLogsPage(),
              ),
            ],
          ),
          GoRoute(
            path: 'images',
            builder: (context, state) => const ImageSourcePage(),
          ),
          GoRoute(
            path: 'source',
            builder: (context, state) => const SettingsSectionPage(section: 'source'),
          ),
          GoRoute(
            path: 'playback',
            builder: (context, state) => const SettingsSectionPage(section: 'playback'),
          ),
          GoRoute(
            path: 'match',
            builder: (context, state) => const SettingsSectionPage(section: 'match'),
          ),
          GoRoute(
            path: 'worker',
            builder: (context, state) => const SettingsSectionPage(section: 'worker'),
          ),
          GoRoute(
            path: 'advanced',
            builder: (context, state) => const SettingsSectionPage(section: 'advanced'),
          ),
          GoRoute(
            path: 'backup',
            builder: (context, state) => const BackupSettingsPage(),
          ),
        ],
      ),
      GoRoute(
        path: RouterPath.logs,
        builder: (context, state) => const LogsPage(),
      ),
      GoRoute(
        path: RouterPath.tasks,
        builder: (context, state) => const TasksPage(),
      ),
      GoRoute(
        path: '/library/files/:fileId/match',
        builder: (context, state) {
          final fileId = _pathId(state, 'fileId');
          final extra = state.extra;
          final args = extra is ManualMatchArgs
              ? extra
              : ManualMatchArgs(
                  fileId: fileId,
                  fileName: state.uri.queryParameters['fileName'] ?? '',
                  parsedTitle: state.uri.queryParameters['parsedTitle'],
                  parsedYear: int.tryParse(state.uri.queryParameters['parsedYear'] ?? ''),
                  parsedSeason: int.tryParse(state.uri.queryParameters['parsedSeason'] ?? ''),
                  parsedEpisode: int.tryParse(state.uri.queryParameters['parsedEpisode'] ?? ''),
                  initialKind: state.uri.queryParameters['kind'],
                  title: state.uri.queryParameters['title'] ?? 'match.title',
                );
          return ManualMatchPage(args: args);
        },
      ),
      GoRoute(
        path: '/works/detail',
        builder: (context, state) => WorkExternalPage(
          provider: state.uri.queryParameters['provider'] ?? 'tmdb',
          externalId: state.uri.queryParameters['externalId'] ?? '',
          kind: state.uri.queryParameters['kind'] ?? '',
        ),
      ),
      GoRoute(
        path: '/works/:id',
        builder: (context, state) => _TvGate(
          tv: TvWorkPage(id: _pathId(state, 'id')),
          phone: WorkPage(id: _pathId(state, 'id')),
        ),
        routes: [
          GoRoute(
            path: 'seasons/:season',
            builder: (context, state) => SeasonPage(
              workId: _pathId(state, 'id'),
              seasonNumber: _pathId(state, 'season'),
            ),
            routes: [
              GoRoute(
                path: 'episodes/:episode',
                builder: (context, state) => EpisodePage(
                  workId: _pathId(state, 'id'),
                  seasonNumber: _pathId(state, 'season'),
                  episodeNumber: _pathId(state, 'episode'),
                ),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/playlists/:id',
        builder: (context, state) => PlaylistPage(id: _pathId(state, 'id')),
      ),
      GoRoute(
        path: '/collections/:id',
        builder: (context, state) => CollectionPage(
          id: Uri.decodeComponent(state.pathParameters['id'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/people/:provider/:externalId',
        builder: (context, state) => PersonPage(
          provider: Uri.decodeComponent(state.pathParameters['provider'] ?? ''),
          externalId: Uri.decodeComponent(state.pathParameters['externalId'] ?? ''),
        ),
      ),
    ],
  );
});

int _pathId(GoRouterState state, String name) => int.tryParse(state.pathParameters[name] ?? '') ?? 0;

class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(sessionProvider, (previous, next) => notifyListeners());
    ref.listen(tvModeProvider, (previous, next) => notifyListeners());
  }
}

class _TvGate extends ConsumerWidget {
  const _TvGate({required this.tv, required this.phone});

  final Widget tv;
  final Widget phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(tvModeProvider).enabled ? tv : phone;
  }
}

class _SplashPage extends StatelessWidget {
  const _SplashPage();

  @override
  Widget build(BuildContext context) {
    return const ColoredBox(color: FolioColors.bgDeep);
  }
}
