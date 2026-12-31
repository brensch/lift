/// Every page the app can open, by path, and where signing in, permissions
/// and setup send you first.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import 'gen/workout/v1/group.pb.dart' show GetGymBroStatsResponse;
import 'gen/workout/v1/workout.pb.dart'
    show
        ExercisePlan,
        GetExerciseProgressResponse,
        GetMuscleGroupResponse,
        GetProgramResponse,
        Quote,
        Ticket,
        WorkoutTemplate,
        WorkoutWithSummary;
import 'services/app_icon.dart' show AppIconChoice;
import 'services/app_logger.dart';
import 'services/app_navigation.dart';
import 'services/onboarding_draft.dart';
import 'services/permissions_service.dart';
import 'services/page_tracker.dart';
import 'services/error_modal_service.dart';
import 'widgets/multiplayer_modal.dart';
import 'logic/history_filter.dart';
import 'providers/auth_provider.dart';
import 'providers/workout_provider.dart';
import 'screens/launch_page.dart';
import 'screens/workout/note_page.dart';
import 'screens/workout/save_workout_page.dart';
import 'screens/food_screen.dart';
import 'screens/login_screen.dart';
import 'screens/other_app_import_screen.dart';
import 'screens/sort_lifts_screen.dart';
import 'screens/permissions_screen.dart';
import 'screens/workout/workout_clock_page.dart';
import 'screens/workout/workout_pages.dart';
import 'screens/workout_tab.dart';
import 'screens/completed_workout_screen.dart';
import 'screens/open_loaded.dart';
import 'screens/body_measure_screen.dart';
import 'screens/body_record_screen.dart';
import 'screens/body_screen.dart';
import 'screens/lifts_screen.dart';
import 'screens/gym_bro_screen.dart';
import 'screens/history_screen.dart';
import 'screens/leaderboard_screen.dart';
import 'screens/muscle_map_screen.dart';
import 'screens/muscles/group_screen.dart';
import 'screens/muscles/muscles_page.dart';
import 'logic/exercises.dart' show MuscleCatalog;
import 'screens/next_lift_screen.dart';
import 'screens/next_workout_screen.dart';
import 'screens/schedule_screen.dart';
import 'screens/exercise_detail_screen.dart';
import 'screens/exercise_log_screen.dart';
import 'screens/sound_settings_screen.dart';
import 'screens/debug_notifications_screen.dart';
import 'screens/debug_logs_screen.dart';
import 'screens/add_passkey_screen.dart';
import 'screens/passkeys_screen.dart';
import 'screens/program_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/your_data_screen.dart';
import 'screens/app_icon_screen.dart';
import 'screens/plate_colors_screen.dart';
import 'screens/profile_marker_screen.dart';
import 'screens/onboarding/onboarding_screen.dart';
import 'screens/build_info_screen.dart';
import 'screens/changelog_screen.dart';
import 'screens/quotes_screen.dart';
import 'screens/report_bug_screen.dart';
import 'screens/tickets_screen.dart';
import 'screens/connect_ai_screen.dart';
import 'widgets/exit_guard.dart';
import 'widgets/main_layout.dart';
import 'widgets/recovery_alert_banner.dart';
import 'widgets/session_expired_banner.dart';
import 'logic/clock.dart';
import 'logic/busy.dart';

/// Every muscle's last 7 days.
Widget musclesPage() =>
    MuscleCatalog.small ? const MusclesPage() : const MuscleMapScreen();

/// The app's one router, made once as it starts: the pages answer to these
/// two, and are sent elsewhere as they change.
GoRouter appRouter({
  required AuthProvider authProvider,
  required WorkoutProvider workoutProvider,
}) => GoRouter(
  navigatorKey: ErrorModalService.rootNavigatorKey,
  // Page-view tracking. Each navigator needs its own observer; routes
  // added below are picked up with no further code.
  observers: [PageTrackObserver(), RouteMotion()],
  refreshListenable: Listenable.merge([
    authProvider,
    workoutProvider.onboarded,
    workoutProvider.started,
    PermissionsService.instance,
  ]),
  redirect: (context, state) => _redirect(state, authProvider, workoutProvider),
  routes: [
    _route(path: '/starting', builder: (_, __) => const LaunchPage()),
    _route(path: '/login', builder: (_, __) => const LoginScreen()),
    _route(path: '/permissions', builder: (_, __) => const PermissionsScreen()),
    _route(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
    ShellRoute(
      navigatorKey: shellNavigatorKey,
      observers: [PageTrackObserver(), RouteMotion()],
      // The banner here, not in MainLayout: the tutorial's sandbox
      // layout has no session to lose.
      pageBuilder: (context, state, child) => _page(
        state,
        ExitGuard(
          child: SessionExpiredBanner(
            child: RecoveryAlertBanner(
              location: state.uri.path,
              child: MainLayout(child: child),
            ),
          ),
        ),
      ),
      // One stack: home (or the live workout) at '/', and every other
      // page pushed over it with `context.push`, so each has a back
      // arrow that pops to where it was opened from. Nothing replaces
      // the stack except signing in or out.
      routes: [
        _route(path: '/', builder: (_, __) => const WorkoutTab()),
        _route(
          path: '/workout/log',
          builder: (_, __) => const WorkoutLogPage(),
        ),
        _route(
          path: '/workout/save',
          builder: (_, state) =>
              SaveWorkoutPage(endedAtMs: loadedAs<int>(state) ?? Clock.nowMs()),
        ),
        _route(
          path: '/workout/note',
          builder: (_, state) => NotePage(
            target:
                loadedAs<NoteTarget>(state) ??
                (setId: '', note: null, fromLog: false),
          ),
        ),
        _route(
          path: '/workout/clock',
          builder: (_, __) => const WorkoutClockPage(),
        ),
        _route(
          path: '/workout/heart',
          builder: (_, __) => const WorkoutHeartPage(),
        ),
        _route(
          path: '/workout/:id/log',
          builder: (_, state) =>
              PastWorkoutLogPage(loaded: loadedAs<CompletedWorkoutData>(state)),
        ),
        _route(
          path: '/workout/:id/heart',
          builder: (_, state) => PastWorkoutHeartPage(
            loaded: loadedAs<CompletedWorkoutData>(state),
          ),
        ),
        GoRoute(
          path: '/workout/:id/completed',
          pageBuilder: (_, state) {
            final ended = loadedAs<EndedWorkout>(state);
            final page = _page(
              state,
              CompletedWorkoutScreen(
                workoutId: state.pathParameters['id']!,
                isHistory: state.uri.queryParameters['isHistory'] == 'true',
                // Loaded before it opens (openPastWorkout, or as the
                // workout ended): whole from the first frame.
                loaded: ended?.loaded ?? loadedAs<CompletedWorkoutData>(state),
              ),
            );
            // Just ended: it rises over the workout, as a dialog does.
            return ended == null
                ? page
                : MaterialPage<void>(
                    key: page.key,
                    name: page.name,
                    arguments: page.arguments,
                    restorationId: page.restorationId,
                    fullscreenDialog: true,
                    child: page.child,
                  );
          },
        ),
        _route(
          path: '/lifts',
          builder: (_, state) =>
              LiftsScreen(loaded: loadedAs<GetExerciseProgressResponse>(state)),
        ),
        _route(
          path: '/multiplayer',
          builder: (_, __) => const MultiplayerModal(),
        ),
        _route(
          path: '/gym-bro/:id',
          builder: (_, state) => GymBroScreen(
            userId: state.pathParameters['id']!,
            loaded: loadedAs<GetGymBroStatsResponse>(state),
          ),
        ),
        _route(
          path: '/leaderboard',
          builder: (_, state) => LeaderboardScreen(
            loaded: loadedAs<GetGymBroStatsResponse>(state),
          ),
        ),
        _route(path: '/body', builder: (_, __) => const BodyScreen()),
        _route(
          path: '/body/record',
          builder: (_, __) => const BodyRecordScreen(),
        ),
        _route(
          path: '/body/measure/:id',
          builder: (_, state) =>
              BodyMeasureScreen(id: state.pathParameters['id']!),
        ),
        _route(
          path: '/schedule',
          builder: (_, state) => ScheduleScreen(
            history: loadedAs<List<WorkoutWithSummary>>(state) ?? const [],
          ),
        ),
        _route(
          path: '/next/lift',
          builder: (_, state) => NextLiftScreen(
            plan: loadedAs<ExercisePlan>(state) ?? ExercisePlan(),
          ),
        ),
        _route(path: '/muscles', builder: (_, __) => musclesPage()),
        _route(
          path: '/muscles/:group',
          builder: (_, state) => MuscleGroupScreen(
            id: state.pathParameters['group']!,
            loaded: loadedAs<GetMuscleGroupResponse>(state),
          ),
        ),
        _route(
          path: '/next',
          builder: (_, state) {
            final next = loadedAs<NextWorkoutLoaded>(state);
            return NextWorkoutScreen(
              template: next?.template ?? WorkoutTemplate(),
              plan: next?.plan,
              program: next?.program,
            );
          },
        ),
        _route(
          path: '/history',
          builder: (_, state) => HistoryScreen(
            loaded: loadedAs<HistoryLoaded>(state),
            filter: HistoryFilter.fromQuery(state.uri.queryParametersAll),
          ),
        ),
        _route(
          path: '/connect-ai',
          builder: (_, __) => const ConnectAiScreen(),
        ),
        _route(
          path: '/exercise/:ex/log',
          builder: (_, state) => ExerciseLogScreen(
            exercise: state.pathParameters['ex'] ?? '',
            loaded: loadedAs<ExerciseLog>(state),
          ),
        ),
        _route(
          path: '/exercise/:ex',
          builder: (_, state) {
            return ExerciseDetailScreen(
              exercise: state.pathParameters['ex'] ?? '',
              loaded: loadedAs<GetExerciseProgressResponse>(state),
            );
          },
        ),
        _route(
          path: '/sound-settings',
          builder: (_, __) => const SoundSettingsScreen(),
        ),
        _route(
          path: '/program',
          builder: (_, state) =>
              ProgramScreen(loaded: loadedAs<GetProgramResponse>(state)),
        ),
        _route(path: '/passkeys', builder: (_, __) => const PasskeysScreen()),
        _route(
          path: '/passkeys/add',
          // Stuck passkeys: remove `from` once none is left
          // (docs/architecture/auth.md).
          builder: (_, state) => AddPasskeyScreen(
            fromBanner: state.uri.queryParameters['from'] == 'banner',
          ),
        ),
        _route(
          path: '/debug-notifications',
          builder: (_, state) =>
              DebugNotificationsScreen(loaded: loadedAs<Notifications>(state)),
        ),
        _route(
          path: '/debug-logs',
          builder: (_, state) =>
              DebugLogsScreen(loaded: loadedAs<List<LogEntry>>(state)),
        ),
        _route(
          path: '/report-bug',
          builder: (_, state) => TicketsScreen(
            loaded: loadedAs<List<Ticket>>(state),
            open: int.tryParse(state.uri.queryParameters['ticket'] ?? ''),
          ),
        ),
        _route(
          path: '/quotes',
          builder: (_, state) =>
              QuotesScreen(loaded: loadedAs<List<Quote>>(state)),
        ),
        _route(
          path: '/quotes/new',
          builder: (_, __) => const SuggestQuoteScreen(),
        ),
        _route(
          path: '/report-bug/new',
          builder: (_, __) => const ReportBugScreen(),
        ),
        _route(
          path: '/report-bug/ticket',
          builder: (_, state) => TicketScreen(
            loaded:
                loadedAs<TicketLoaded>(state) ??
                (ticket: Ticket(), photo: null),
          ),
        ),
        _route(
          path: '/changelog',
          builder: (_, state) =>
              ChangelogScreen(loaded: loadedAs<List<Release>>(state)),
        ),
        _route(
          path: '/build-info',
          builder: (_, state) =>
              BuildInfoScreen(loaded: loadedAs<BuildInfo>(state)),
        ),
        _route(path: '/settings', builder: (_, __) => const SettingsScreen()),
        for (final group in SettingsGroup.values)
          _route(
            path: group.path,
            builder: (_, __) => SettingsGroupScreen(group: group),
          ),
        _route(
          path: '/settings/profile-marker',
          builder: (_, __) => const ProfileMarkerScreen(),
        ),
        _route(
          path: '/settings/plate-colors',
          builder: (_, __) => const PlateColorsScreen(),
        ),
        // The food the menu's calories are counted in, from its total.
        _route(
          path: '/foods',
          builder: (_, state) =>
              FoodScreen(loaded: loadedAs<FoodsLoaded>(state)),
        ),
        _route(
          path: '/settings/app-icon',
          builder: (_, state) =>
              AppIconScreen(loaded: loadedAs<AppIconChoice>(state)),
        ),
        // Import/Export, from the menu; and the Strong/Hevy import
        // straight away when another app shares a file (its text as the
        // extra).
        _route(path: '/data', builder: (_, __) => const YourDataScreen()),
        _route(path: '/data/sort', builder: (_, __) => const SortLiftsScreen()),
        _route(
          path: '/data/other',
          builder: (_, state) =>
              OtherAppImportScreen(csv: state.extra as String?),
        ),
      ],
    ),
  ],
);

/// A route whose page is material_ui's [MaterialPage], so it opens with the
/// platform's transition (and iOS swipe-back). go_router only does that
/// itself when it finds flutter/material's `MaterialApp` above it, and the app
/// is a material_ui `MaterialApp`, so left to itself every route would get a
/// `NoTransitionPage`.
GoRoute _route({
  required String path,
  required Widget Function(BuildContext context, GoRouterState state) builder,
}) => GoRoute(
  path: path,
  pageBuilder: (context, state) => _page(state, builder(context, state)),
);

/// The page go_router's `MaterialApp` configuration would build.
MaterialPage<void> _page(GoRouterState state, Widget child) => MaterialPage(
  key: state.pageKey,
  name: state.name ?? state.path,
  arguments: <String, String>{
    ...state.pathParameters,
    ...state.uri.queryParameters,
  },
  restorationId: state.pageKey.value,
  child: child,
);

String? _redirect(
  GoRouterState state,
  AuthProvider authProvider,
  WorkoutProvider workoutProvider,
) {
  // Hold on a blank page until the saved session has been read (a few
  // milliseconds), rather than sending someone who is signed in to the
  // login screen and then yanking them home.
  final isStarting = state.matchedLocation == '/starting';
  if (!authProvider.sessionLoaded || PermissionsService.instance.reading) {
    return isStarting ? null : '/starting';
  }

  final loggedIn = authProvider.isLoggedIn;
  // Signed in, the app waits on its launch page until Home has what it
  // shows, wherever it was headed: Home then opens drawn, never on a
  // spinner.
  if (loggedIn && !workoutProvider.started.value) {
    return isStarting ? null : '/starting';
  }
  if (isStarting) return loggedIn ? '/' : '/login';
  final isLogin = state.matchedLocation == '/login';
  final isOnboarding = state.matchedLocation == '/onboarding';

  if (!loggedIn && !isLogin) return '/login';
  // Signed out of the server but not of the phone: /login is how you
  // sign in again to sync.
  if (isLogin && authProvider.hasServerSession) return '/';

  // Every permission, once per install, before anything else.
  final isPermissions = state.matchedLocation == '/permissions';
  if (loggedIn && PermissionsService.instance.needsRequest) {
    return isPermissions ? null : '/permissions';
  }
  if (isPermissions) return '/';

  // Route brand-new users to setup: an account is onboarded once it
  // has any templates or workouts, unless they left setup part way.
  if (loggedIn &&
      !isOnboarding &&
      OnboardingDraft.needsSetup(authProvider.userId, workoutProvider.home)) {
    return '/onboarding';
  }

  return null;
}
