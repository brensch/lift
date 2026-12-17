import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:app_links/app_links.dart' as app_links;

import 'app_router.dart';
import 'gen/copy.dart';
import 'gen/workout/v1/workout.pb.dart' show Suggestion;
import 'services/server_fill.dart';
import 'services/due_reminder.dart';
import 'services/app_logger.dart';
import 'services/notification_service.dart';
import 'services/onboarding_draft.dart';
import 'services/permissions_service.dart';
import 'services/shared_file_service.dart';
import 'services/toast.dart';
import 'services/page_tracker.dart';
import 'services/grpc_client.dart';
import 'services/auth_service.dart';
import 'services/account_sync.dart';
import 'services/workout_service.dart';
import 'services/multiplayer_service.dart';
import 'services/error_modal_service.dart';
import 'services/platform_wearable_bridge_service.dart';
import 'services/push_service.dart';
import 'widgets/push_prompt.dart';
import 'widgets/suggestion_screen.dart';
import 'services/wearable_bridge_service.dart';
import 'services/wearable_sync_coordinator.dart';
import 'providers/auth_provider.dart';
import 'providers/body_provider.dart';
import 'widgets/common/transition_done.dart';
import 'widgets/update_required_banner.dart';
import 'providers/workout_provider.dart';
import 'providers/multiplayer_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/sound_provider.dart';
import 'theme/app_theme.dart';
import 'screens/completed_workout_screen.dart';
import 'widgets/connect_ai.dart' show AiHint;

// Configure server address. Debug builds default to localhost, but can be
// overridden with --dart-define=SERVER_HOST=... and --dart-define=SERVER_PORT=...
// A release talks to the server's own TLS listener (8443; 8444 for the dev
// backend), not through Caddy on 443, which serves the website.
const _defaultServerHost = kReleaseMode ? 'schlift.com' : 'localhost';
const _defaultServerPort = kReleaseMode ? '8443' : '50051';
const serverHost = String.fromEnvironment(
  'SERVER_HOST',
  defaultValue: _defaultServerHost,
);
const _serverPortValue = String.fromEnvironment(
  'SERVER_PORT',
  defaultValue: _defaultServerPort,
);
final int serverPort = int.parse(_serverPortValue);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The log file: what's logged meanwhile waits for it.
  unawaited(AppLogger.instance.attach());
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await NotificationService.init();
  unawaited(NotificationService.cancelStaleTimers());
  // Settings shows the due reminder's switch from its first frame.
  await DueReminder.enabled();
  await PermissionsService.instance.load();
  // The pages that edit the programme open knowing whether the AI line
  // was put away.
  await AiHint.load();
  // The faces, so the first frame is laid out in them.
  try {
    await loadFonts();
  } catch (e) {
    AppLogger.instance.warn('fonts', 'not preloaded: $e');
  }
  // Stamp every RPC with the app version for the server's update gate.
  try {
    final info = await PackageInfo.fromPlatform();
    AuthInterceptor.appVersion = info.version;
  } catch (_) {
    // Best-effort: a missing header just skips the gate.
  }
  runApp(const SchliftApp());
}

class SchliftApp extends StatefulWidget {
  const SchliftApp({super.key});

  @override
  State<SchliftApp> createState() => _SchliftAppState();
}

class _SchliftAppState extends State<SchliftApp> with WidgetsBindingObserver {
  late final GrpcClient _grpcClient;
  late final AccountSync _accountSync;
  late final WorkoutServiceWrapper _account;
  late final AuthService _authService;
  late final AuthProvider _authProvider;
  late final BodyProvider _bodyProvider;
  late final WorkoutProvider _workoutProvider;
  late final MultiplayerProvider _multiplayerProvider;
  late final SettingsProvider _settingsProvider;
  late final SoundProvider _soundProvider;
  late final WearableBridgeService _wearableBridgeService;
  late final WearableSyncCoordinator _wearableSyncCoordinator;
  late final GoRouter _router;
  StreamSubscription? _linkSubscription;
  // A join token from a link tapped before login/signup — held until auth lands,
  // then completed. Lets an invite work on a cold first open, not just when
  // already signed in.
  String? _pendingJoinToken;

  /// A CSV another app shared to Schlift (SharedFileService), waiting for an
  /// open account and the permissions screen to be done before it opens in
  /// the Strong/Hevy import.
  String? _pendingShared;

  /// The account open on this phone, and whether the server knows us.
  String? _openUserId;
  bool _hadServerSession = false;

  /// The body weight from Health, when it was measured after the latest
  /// the account has: on opening the account, on signing in to the server
  /// and at the start of each workout (whose calories count it).
  Future<void> _syncBodyWeightFromHealth() async {
    await _bodyProvider.syncFromHealth();
  }

  /// Everything that reads the account, read again.
  Future<void> _reloadAccount() async {
    final userId = _authProvider.userId;
    if (userId == null) return;
    await _settingsProvider.load();
    await _bodyProvider.load();
    await _workoutProvider.loadActiveWorkout(userId);
    await OnboardingDraft.settle(userId, _workoutProvider.home);
    _fillHeartRate();
  }

  /// Heart rate the server holds that this phone doesn't keep (an account
  /// sent whole leaves it out), filled in behind whatever is on screen.
  void _fillHeartRate() {
    if (!_accountSync.connected) return;
    unawaited(ServerFill.heartRate(_account, _grpcClient));
  }

  /// Open the account on this phone (restoring it from the server on a
  /// fresh install), then everything that reads it.
  Future<void> _openAccount(String userId) async {
    try {
      await _accountSync.signIn(userId, _authProvider.username ?? '');
    } catch (e) {
      // The file wouldn't open: the startup error screen says so, rather
      // than a spinner that never ends.
      AppLogger.instance.error('Startup', 'account open failed', {
        'error': e.toString(),
      });
      _workoutProvider.reportLoadError(e);
      return;
    }
    // Setup left part way, before Home says where to go.
    await OnboardingDraft.load(userId);
    await _settingsProvider.load();
    await _bodyProvider.load();
    await _workoutProvider.loadActiveWorkout(userId);
    await OnboardingDraft.settle(userId, _workoutProvider.home);
    // Health's weight reads on the phone, signed in to the server or not.
    unawaited(_syncBodyWeightFromHealth());
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _grpcClient = GrpcClient(host: serverHost, port: serverPort);
    _authService = AuthService(grpcClient: _grpcClient);
    PageTracker.instance.attach(
      _grpcClient,
      isLoggedIn: () => _authProvider.hasServerSession,
    );

    _authProvider = AuthProvider(
      authService: _authService,
      grpcClient: _grpcClient,
    );

    // The account lives on this phone; the stream keeps the server level.
    _accountSync = AccountSync(_grpcClient);
    // With no session the server would turn the stream down.
    _accountSync.canDial = () => _authProvider.hasServerSession;
    _accountSync.onCaughtUp = _reloadAccount;
    _accountSync.onSessionRejected = () {
      // Nothing of the account on this phone yet: sign in from the start.
      if (!_accountSync.isReady) {
        unawaited(_authProvider.logout());
        return;
      }
      unawaited(_authProvider.expireSession(message: copy.sessionExpired));
    };
    _account = WorkoutServiceWrapper(_accountSync);
    _settingsProvider = SettingsProvider(_account);
    _soundProvider = SoundProvider();
    _workoutProvider = WorkoutProvider(_account, _settingsProvider);
    _bodyProvider = BodyProvider(_account, _authProvider);
    // A workout's calories count the person's latest weight.
    _bodyProvider.addListener(
      () => _workoutProvider.setBodyWeightKg(_bodyProvider.kg),
    );
    _workoutProvider.setSoundProvider(_soundProvider);
    // The startup error's Retry opens the account again (a no-op when it is
    // open), then loads; a load alone would wait on an account never opened.
    _workoutProvider.onRetryStartup = () async {
      // Open, but the server hasn't brought what's in it: ask again.
      if (_accountSync.core != null && !_accountSync.isReady) {
        _accountSync.retryFirstSync();
        return;
      }
      final userId = _openUserId;
      if (userId != null) await _openAccount(userId);
    };
    _multiplayerProvider = MultiplayerProvider(
      MultiplayerServiceWrapper(_grpcClient),
      feed: _accountSync,
    );
    // A workout remembers the session it's trained in, joined mid-way or
    // not: when the session changes, and when a workout starts in one (the
    // server holds a workout's events until it ends, so nothing comes back
    // from the stream to say so).
    void recordSession() {
      final sessionId = _accountSync.session.sessionId;
      if (sessionId.isNotEmpty) {
        unawaited(_workoutProvider.recordSession(sessionId));
      }
    }

    _accountSync.addListener(recordSession);
    _workoutProvider.addListener(recordSession);
    _wearableBridgeService = createWearableBridgeService();
    _wearableSyncCoordinator = WearableSyncCoordinator(
      workoutProvider: _workoutProvider,
      multiplayerProvider: _multiplayerProvider,
      settingsProvider: _settingsProvider,
      bridgeService: _wearableBridgeService,
      myUserId: () => _authProvider.userId ?? '',
      myEmoji: () => _authProvider.profileEmoji,
    );
    unawaited(_wearableSyncCoordinator.init());
    _workoutProvider.onWorkoutEnded = (workoutId) async {
      // Its summary loaded first, so the page slides in whole: no spinner
      // swapped for it mid-way.
      CompletedWorkoutData? loaded;
      try {
        loaded = await loadCompletedWorkout(_account, workoutId);
      } catch (_) {
        // The page loads it itself, and says if it can't.
      }
      final navigator = ErrorModalService.rootNavigatorKey.currentState;
      if (navigator == null) return;
      // One of the router's pages, as its history twin is: what it opens
      // (the log, the heart rate, a lift) then goes over it, not under.
      // If the session diverged from its template (or started empty), the
      // summary offers to fold it back.
      final EndedWorkout ended = (
        loaded: loaded,
        offer: _workoutProvider.takePendingTemplateOffer(),
      );
      // Saved from the save page: the summary takes its place, so
      // closing it goes home, not back to a workout that's over.
      final from = _router.routerDelegate.currentConfiguration.last;
      final path = '/workout/$workoutId/completed';
      unawaited(
        from.matchedLocation == '/workout/save'
            ? _router.pushReplacement<void>(path, extra: ended)
            : _router.push<void>(path, extra: ended),
      );
      await WidgetsBinding.instance.endOfFrame;
      ModalRoute<dynamic>? top;
      navigator.popUntil((route) {
        top ??= route is ModalRoute ? route : null;
        return true;
      });
      if (top case final route?) await transitionDone(route);
    };

    // Listen to auth changes: clear state on logout, load settings on login.
    // This covers mid-session signups/logins (not just app startup).
    _workoutProvider.onWorkoutStarted = () =>
        unawaited(_syncBodyWeightFromHealth());
    _authProvider.addListener(() {
      final userId = _authProvider.userId;
      if (userId != _openUserId) {
        if (_openUserId != null) {
          // Before the workout is cleared: the watch needs its id.
          unawaited(_wearableSyncCoordinator.signOut());
          PageTracker.instance.onLogout();
          // The workout goes before the settings: clearing settings tells
          // the watch coordinator, which would otherwise republish the old
          // workout after the watch was told it had ended.
          _workoutProvider.clear();
          _settingsProvider.clear();
          _bodyProvider.clear();
          unawaited(_soundProvider.reset());
          unawaited(_accountSync.signOut());
          _multiplayerProvider.clear();
        }
        _openUserId = userId;
        if (userId != null) {
          _soundProvider.load();
          unawaited(_openAccount(userId));
        }
        _hadServerSession = false;
      }
      // Signed in to the server (at the start, or again after the session
      // lapsed): sync and multiplayer can run.
      final hasServerSession = _authProvider.hasServerSession;
      // A file shared before the account was open.
      _openShared();
      if (userId != null && hasServerSession && !_hadServerSession) {
        PageTracker.instance.onLogin();
        _accountSync.redial();
        unawaited(_syncBodyWeightFromHealth());
        _multiplayerProvider.startSync();
        unawaited(PushService.register(_grpcClient));
        // Complete a join from a link tapped before this login/signup.
        if (_pendingJoinToken != null) {
          final token = _pendingJoinToken!;
          _pendingJoinToken = null;
          _multiplayerProvider.joinViaInvite(token);
        }
      }
      // The session lapsed: multiplayer stops asking until signed in again.
      if (userId != null && !hasServerSession && _hadServerSession) {
        _multiplayerProvider.stopSync();
      }
      _hadServerSession = hasServerSession;
    });

    // Load persisted state at app startup. The auth listener above handles
    // login-transition side effects after this notifies.
    _authProvider.loadSession();

    _router = appRouter(
      authProvider: _authProvider,
      workoutProvider: _workoutProvider,
    );

    // A notification tapped, the one that opened the app included.
    PushService.listen(_openedNotification);

    // A Hevy, Strong or StrongLifts export shared to Schlift: into the import.
    unawaited(
      SharedFileService.instance.start((text) {
        _pendingShared = text;
        _openShared();
      }),
    );
    PermissionsService.instance.addListener(_openShared);
    // Notifications allowed since: the phone can be sent them now.
    PermissionsService.instance.addListener(() {
      if (_authProvider.hasServerSession) {
        unawaited(PushService.register(_grpcClient));
      }
    });

    // Initial deep link
    app_links.AppLinks().getInitialLink().then((uri) {
      if (uri != null) _handleDeepLink(uri);
    });

    // Subscribed deep links. Joining is link-only: an https://schlift.com/?join=…
    // App Link / Universal Link opens the app straight into the session. No
    // clipboard scan, no manual paste.
    _linkSubscription = app_links.AppLinks().uriLinkStream.listen((uri) {
      _handleDeepLink(uri);
    });
  }

  /// Opens the shared file in the import once an account is open and
  /// nothing comes first (the permissions screen).
  /// A tapped notification: its prompt asked, or its page opened, once the
  /// app has a page to show it over.
  void _openedNotification(PushPayload payload, [int tries = 0]) {
    final context = ErrorModalService.rootNavigatorKey.currentContext;
    if (context == null) {
      if (tries < 100) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _openedNotification(payload, tries + 1),
        );
      }
      return;
    }
    unawaited(
      openPushPayload(
        context,
        payload,
        PushActions(
          respondJoinRequest: _multiplayerProvider.respondToJoinRequest,
          joinInvite: (token) => _multiplayerProvider.joinViaInvite(token),
          open: (path) => unawaited(_router.push(path)),
          openSuggestion: (id) => _openSuggestion(context, id),
          openChanges: _openChanges,
        ),
      ),
    );
  }

  /// The suggestion [id], once this phone has it: a notification can come
  /// before the account's events do, so it is looked for again a few
  /// times while they arrive. Never arrived, the app stays where it is;
  /// one answered already opens saying so. A second tap while one is
  /// being looked for opens nothing more.
  Future<void> _openSuggestion(BuildContext context, String id) async {
    if (!_openingSuggestions.add(id)) return;
    try {
      await _findAndOpenSuggestion(context, id);
    } finally {
      _openingSuggestions.remove(id);
    }
  }

  final _openingSuggestions = <String>{};

  /// Home, with the changes a friend sent waiting on it: the bottom page
  /// (Home, or the workout under way, where a change to it shows on its
  /// lift). The change [id] can come before the account's events do, so
  /// they're looked at again a few times while they arrive.
  Future<void> _openChanges(String id) async {
    while (_router.canPop()) {
      _router.pop();
    }
    bool found() =>
        id.isEmpty || _workoutProvider.changes.any((c) => c.id == id);
    if (id.isEmpty) await _workoutProvider.refreshChanges();
    for (var i = 0; i < 10 && !found(); i++) {
      await _workoutProvider.refreshChanges();
      if (!found()) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
  }

  Future<void> _findAndOpenSuggestion(BuildContext context, String id) async {
    Suggestion? found() =>
        _workoutProvider.suggestions.where((s) => s.id == id).firstOrNull;
    for (var i = 0; i < 10 && found() == null; i++) {
      await _workoutProvider.refreshSuggestions();
      if (found() == null) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    final suggestion = found();
    if (suggestion == null || !context.mounted) return;
    await openSuggestion(context, suggestion);
  }

  void _openShared() {
    final text = _pendingShared;
    if (text == null ||
        !_authProvider.sessionLoaded ||
        !_authProvider.isLoggedIn ||
        PermissionsService.instance.needsRequest) {
      return;
    }
    _pendingShared = null;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _router.push('/data/other', extra: text),
    );
  }

  void _handleDeepLink(Uri uri) {
    final joinToken = uri.queryParameters['join'];
    if (joinToken == null || joinToken.isEmpty) return;
    if (_authProvider.hasServerSession) {
      _multiplayerProvider.joinViaInvite(joinToken);
    } else {
      // Not signed in yet (cold open from the link) — remember it; the auth
      // listener joins as soon as login/signup completes.
      _pendingJoinToken = joinToken;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AppLogger.instance.info('App', 'lifecycle', {'state': state.name});
    // The app may not come back: what's logged goes to the file now.
    if (state == AppLifecycleState.paused) {
      unawaited(AppLogger.instance.flush());
    }
    // Nothing is reconnected here on resume: the account's stream asks
    // whether its connection still answers and replaces it only if not
    // (`AccountSync`), and every call shares that connection.
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    PageTracker.instance.detach();
    _linkSubscription?.cancel();
    PermissionsService.instance.removeListener(_openShared);
    unawaited(_wearableSyncCoordinator.dispose());
    _grpcClient.shutdown();
    _authProvider.dispose();
    _workoutProvider.dispose();
    _multiplayerProvider.dispose();
    _settingsProvider.dispose();
    _soundProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<GrpcClient>.value(value: _grpcClient),
        Provider<WorkoutServiceWrapper>.value(value: _account),
        ChangeNotifierProvider<AccountSync>.value(value: _accountSync),
        Provider<AuthService>.value(value: _authService),
        Provider<WearableBridgeService>.value(value: _wearableBridgeService),
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        ChangeNotifierProvider<BodyProvider>.value(value: _bodyProvider),
        ChangeNotifierProvider<WorkoutProvider>.value(value: _workoutProvider),
        ChangeNotifierProvider<MultiplayerProvider>.value(
          value: _multiplayerProvider,
        ),
        ChangeNotifierProvider<SettingsProvider>.value(
          value: _settingsProvider,
        ),
        ChangeNotifierProvider<SoundProvider>.value(value: _soundProvider),
      ],
      child: MaterialApp.router(
        title: 'Schlift',
        debugShowCheckedModeBanner: false,
        // Short messages (services/toast.dart) are shown through this.
        scaffoldMessengerKey: appMessengerKey,
        theme: AppTheme.theme,
        routerConfig: _router,
        builder: (context, child) =>
            UpdateRequiredBanner(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
