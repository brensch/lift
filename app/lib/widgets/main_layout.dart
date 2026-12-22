import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../providers/auth_provider.dart';
import '../providers/multiplayer_provider.dart';
import 'common/flat.dart';
import 'dialogs/confirm_dialog.dart';
import 'join_request_banner.dart';
import 'menu_profile.dart';
import 'menu_button.dart';
import '../services/app_navigation.dart';
import 'workout_bar/workout_bar_frame.dart';
import '../theme/theme_spec.dart';
import '../theme/app_icons.dart';
import '../screens/quotes_screen.dart';
import '../screens/tickets_screen.dart';
import '../screens/your_data_screen.dart' show precacheYourData;
import '../screens/food_screen.dart';
import '../screens/gym_bro_screen.dart';
import '../screens/history_screen.dart';
import '../screens/program_screen.dart';
import '../screens/body_screen.dart';
import '../screens/lifts_screen.dart';
import '../screens/muscle_map_screen.dart';
import '../screens/changelog_screen.dart';

/// The shell every signed-in page sits in: the menu's button ([AppMenu];
/// the menu itself is over the whole app, [AppMenuHost]) and the banner
/// for a join request. It has no bar of its own; the workout's bar is
/// under the whole app ([WorkoutBarFrame]). Home (or the live workout) is the
/// one page at the bottom of the stack, with the menu button; the menu
/// pushes its pages over it, and each has a title bar with a back arrow.
class MainLayout extends StatelessWidget {
  final Widget child;

  const MainLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mp = context.watch<MultiplayerProvider>();
    final inSession = mp.isInSession ? mp.participants.length + 1 : 0;
    // The menu is over the whole app ([AppMenuHost]); outside it (a test,
    // the tutorial's sandbox) the button opens nothing.
    final host = AppMenuHost.maybeOf(context);
    final page = AppMenu(
      open: host?.open ?? () {},
      inSession: inSession,
      child: child,
    );
    // The shell has no bar, so what's first on screen keeps clear of
    // the status bar itself: the join request when there is one (and
    // the page under it then starts below it), else the page, by its
    // title bar or (home, the workout) its own safe area.
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: mp.incomingRequests.isEmpty
          ? page
          : Column(
              children: [
                SafeArea(
                  bottom: false,
                  child: JoinRequestBanner(request: mp.incomingRequests.first),
                ),
                Expanded(
                  child: MediaQuery.removePadding(
                    context: context,
                    removeTop: true,
                    child: page,
                  ),
                ),
              ],
            ),
    );
  }
}

/// The menu, a drawer from the right over the whole app: the one thing
/// that covers the workout bar. Around [child], the app with its bar
/// ([WorkoutBarFrame]); [AppMenuHost.maybeOf] opens and closes it. While
/// open, back closes it, through [backButtons] (the router's).
class AppMenuHost extends StatefulWidget {
  final Widget child;
  final BackButtonDispatcher? backButtons;

  const AppMenuHost({super.key, required this.child, this.backButtons});

  static AppMenuHostState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<AppMenuHostState>();

  @override
  State<AppMenuHost> createState() => AppMenuHostState();
}

class AppMenuHostState extends State<AppMenuHost> {
  final _drawer = GlobalKey<DrawerControllerState>();
  ChildBackButtonDispatcher? _back;

  void open() => _drawer.currentState?.open();

  void close() => _drawer.currentState?.close();

  Future<bool> _onBack() {
    close();
    return SynchronousFuture(true);
  }

  void _changed(bool opened) {
    if (opened) {
      // Every page past the menu is reached through it: what one shows
      // that must load first loads while it opens.
      precacheYourData(context);
      _back ??= widget.backButtons?.createChildBackButtonDispatcher()
        ?..addCallback(_onBack)
        ..takePriority();
    } else {
      _forgetBack();
    }
  }

  void _forgetBack() {
    if (_back case final back?) {
      back.removeCallback(_onBack);
      widget.backButtons?.forget(back);
      _back = null;
    }
  }

  @override
  void dispose() {
    _forgetBack();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    // The app fills the screen; a closed menu takes no room, so the stack
    // must not size itself to it.
    fit: StackFit.expand,
    children: [
      widget.child,
      DrawerController(
        key: _drawer,
        alignment: DrawerAlignment.end,
        enableOpenDragGesture: false,
        drawerCallback: _changed,
        child: const _MenuDrawer(),
      ),
    ],
  );
}

/// What the menu holds: you, your totals, the pages, then Settings, the
/// version and logging out. It sits beside the app's navigator, so it
/// opens pages from it ([pageContext]).
class _MenuDrawer extends StatelessWidget {
  const _MenuDrawer();

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final colorScheme = Theme.of(context).colorScheme;
    final menu = AppMenuHost.maybeOf(context)!;
    final nav = pageContext(context);

    // The menu opens only from home, so its pages go over home: back
    // from any of them is home again.
    void open(String path) {
      menu.close();
      nav.push(path);
    }

    return Drawer(
      // Beside the navigator: its own overlay, for its tooltips. Inside the
      // drawer, so the drawer keeps its own width.
      child: Overlay.wrap(
        child: SafeArea(
          // The menu, then Settings along the bottom; on a screen too short
          // for both, the whole menu scrolls.
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // You, and your totals. Tap for your own page.
                        MenuProfile(
                          onOpen: () {
                            final me = authProvider.userId;
                            if (me == null) return;
                            menu.close();
                            openGymBro(nav, me);
                          },
                        ),
                        MenuLifetime(
                          onPickFood: (kcal) {
                            menu.close();
                            openFoods(nav, kcal: kcal);
                          },
                        ),
                        // The pages, as rows like every other list in the app (the
                        // Settings page's): an icon, the name, a line under each.
                        FlatRow(
                          icon: AppIcons.workout,
                          large: true,
                          label: copy.menu.lifts,
                          onTap: () {
                            menu.close();
                            openLifts(nav);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.measure,
                          large: true,
                          label: copy.menu.body,
                          onTap: () {
                            menu.close();
                            openBody(nav);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.history,
                          large: true,
                          label: copy.menu.history,
                          onTap: () {
                            menu.close();
                            openHistory(nav);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.program,
                          large: true,
                          label: copy.menu.programme,
                          onTap: () {
                            menu.close();
                            openProgram(nav);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.muscles,
                          large: true,
                          label: copy.menu.muscles,
                          onTap: () {
                            menu.close();
                            openMuscleMap(nav);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.bot,
                          large: true,
                          label: copy.menu.connectAi,
                          onTap: () => open('/connect-ai'),
                        ),
                        FlatRow(
                          icon: AppIcons.download,
                          large: true,
                          label: copy.menu.importExport,
                          onTap: () => open('/data'),
                        ),
                        FlatRow(
                          icon: AppIcons.quotes,
                          large: true,
                          label: copy.menu.motivation,
                          onTap: () {
                            menu.close();
                            openQuotes(nav);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.debug,
                          large: true,
                          label: copy.menu.reportBug,
                          onTap: () {
                            menu.close();
                            openTickets(nav);
                          },
                        ),
                      ],
                    ),
                    // Settings, the version and logging out in one small row
                    // along the bottom. Logging out is red, and asks before
                    // it does it.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: context.tokens.hairline),
                        ),
                      ),
                      child: Row(
                        children: [
                          _SettingsLink(onTap: () => open('/settings')),
                          Expanded(
                            child: _VersionLine(
                              onTap: () {
                                menu.close();
                                openChangelog(nav);
                              },
                            ),
                          ),
                          IconButton(
                            tooltip: copy.menu.logout,
                            onPressed: () async {
                              // Closed first: it covers the pages, and
                              // the question over them.
                              menu.close();
                              final sure = await confirmDialog(
                                nav,
                                title: copy.menu.logoutTitle,
                                body: copy.menu.logoutBody,
                                confirm: copy.menu.logout,
                                cancel: copy.menu.logoutCancel,
                                destructive: true,
                              );
                              if (!sure || !nav.mounted) return;
                              authProvider.logout();
                              nav.go('/login');
                            },
                            icon: Icon(
                              AppIcons.logout,
                              size: context.tokens.size.title,
                              color: colorScheme.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The menu's way to Settings, smaller than its pages.
class _SettingsLink extends StatelessWidget {
  final VoidCallback onTap;

  const _SettingsLink({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.settings, size: t.size.title, color: t.text),
            const SizedBox(width: 10),
            Text(
              copy.menu.settings,
              style: TextStyle(fontSize: t.size.bodyLg, color: t.text),
            ),
          ],
        ),
      ),
    );
  }
}

/// The app's version and the commit it was built from, small, over
/// Settings. Tap for the changelog.
class _VersionLine extends StatelessWidget {
  final VoidCallback onTap;

  const _VersionLine({required this.onTap});

  static final _info = PackageInfo.fromPlatform()..then((i) => _read = i);

  /// The version once read: each opening of the menu shows it at once.
  static PackageInfo? _read;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return FutureBuilder<PackageInfo>(
      future: _info,
      initialData: _read,
      builder: (context, snapshot) {
        final version = snapshot.data?.version ?? '…';
        return InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
            child: Text(
              copy.menu.version.replaceAll('{version}', version),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: t.mono(TextStyle(fontSize: t.size.body, color: t.muted)),
            ),
          ),
        );
      },
    );
  }
}
