import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../providers/auth_provider.dart';
import '../providers/workout_provider.dart';
import '../providers/multiplayer_provider.dart';
import 'common/flat.dart';
import 'dialogs/confirm_dialog.dart';
import 'join_request_banner.dart';
import 'menu_profile.dart';
import 'menu_button.dart';
import 'workout_bar/workout_bottom_bar.dart';
import '../theme/theme_spec.dart';
import '../theme/app_icons.dart';
import '../screens/quotes_screen.dart';
import '../screens/tickets_screen.dart';
import '../screens/your_data_screen.dart' show precacheYourData;
import '../screens/food_screen.dart';
import '../screens/history_screen.dart';
import '../screens/program_screen.dart';
import '../screens/body_screen.dart';
import '../screens/lifts_screen.dart';
import '../screens/muscle_map_screen.dart';
import '../screens/build_info_screen.dart';

/// The shell every signed-in page sits in: the menu (a drawer from the
/// right), the banner for a join request, and the workout's status box along
/// the bottom. It has no bar of its own. Home (or the live workout) is the
/// one page at the bottom of the stack, with the menu button; the menu
/// pushes its pages over it, and each has a title bar with a back arrow.
class MainLayout extends StatelessWidget {
  final Widget child;

  const MainLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final wp = context.watch<WorkoutProvider>();
    final mp = context.watch<MultiplayerProvider>();
    final colorScheme = Theme.of(context).colorScheme;
    final inSession = mp.isInSession ? mp.participants.length + 1 : 0;

    // The menu opens only from home, so its pages go over home: back
    // from any of them is home again.
    void open(String path) {
      Navigator.pop(context);
      context.push(path);
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      endDrawerEnableOpenDragGesture: false,
      // Every page past the menu is reached through it: what one shows
      // that must load first loads while it opens.
      onEndDrawerChanged: (opened) {
        if (opened) precacheYourData(context);
      },
      endDrawer: Drawer(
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
                        // You, and your totals. Tap to edit your profile.
                        MenuProfile(
                          onEditProfile: () => open('/settings/profile-marker'),
                        ),
                        MenuLifetime(
                          onPickFood: (kcal) {
                            Navigator.pop(context);
                            openFoods(context, kcal: kcal);
                          },
                        ),
                        // The pages, as rows like every other list in the app (the
                        // Settings page's): an icon, the name, a line under each.
                        FlatRow(
                          icon: AppIcons.workout,
                          large: true,
                          label: copy.menu.lifts,
                          onTap: () {
                            Navigator.pop(context);
                            openLifts(context);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.measure,
                          large: true,
                          label: copy.menu.body,
                          onTap: () {
                            Navigator.pop(context);
                            openBody(context);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.history,
                          large: true,
                          label: copy.menu.history,
                          onTap: () {
                            Navigator.pop(context);
                            openHistory(context);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.program,
                          large: true,
                          label: copy.menu.programme,
                          onTap: () {
                            Navigator.pop(context);
                            openProgram(context);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.muscles,
                          large: true,
                          label: copy.menu.muscles,
                          onTap: () {
                            Navigator.pop(context);
                            openMuscleMap(context);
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
                          icon: AppIcons.debug,
                          large: true,
                          label: copy.menu.reportBug,
                          onTap: () {
                            Navigator.pop(context);
                            openTickets(context);
                          },
                        ),
                        FlatRow(
                          icon: AppIcons.quotes,
                          large: true,
                          label: copy.menu.motivation,
                          onTap: () {
                            Navigator.pop(context);
                            openQuotes(context);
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
                                Navigator.pop(context);
                                openBuildInfo(context);
                              },
                            ),
                          ),
                          IconButton(
                            tooltip: copy.menu.logout,
                            onPressed: () async {
                              final sure = await confirmDialog(
                                context,
                                title: copy.menu.logoutTitle,
                                body: copy.menu.logoutBody,
                                confirm: copy.menu.logout,
                                cancel: copy.menu.logoutCancel,
                                destructive: true,
                              );
                              if (!sure || !context.mounted) return;
                              Navigator.pop(context);
                              authProvider.logout();
                              context.go('/login');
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
      // The shell has no bar, so what's first on screen keeps clear of
      // the status bar itself: the join request when there is one (and
      // the page under it then starts below it), else the page, by its
      // title bar or (home, the workout) its own safe area.
      body: Builder(
        builder: (context) {
          final menu = AppMenu(
            open: Scaffold.of(context).openEndDrawer,
            inSession: inSession,
            child: child,
          );
          // The keyboard covers the workout bar: the page makes room for
          // only what of it is above the bar.
          final page = _KeyboardOverBar(child: menu);
          if (mp.incomingRequests.isEmpty) return page;
          return Column(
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
          );
        },
      ),
      // Only while a workout runs: the bar takes the bottom of the screen
      // and keeps clear of the system's edge itself. With none, the slot
      // stays empty so the pages and sheets keep that edge (the gesture
      // bar, the screen's rounded corners) by their own safe areas.
      bottomNavigationBar: wp.hasActiveWorkout
          ? WorkoutBottomBar(key: ValueKey(wp.workout?.id ?? 'none'))
          : null,
    );
  }
}

/// [child] with the keyboard as it stands over it: the keyboard rises
/// over the workout bar under [child] (the bar stays put), so a page makes
/// room only for what of the keyboard is above the bar, not its whole
/// height, which would leave a gap the bar's height over the keys.
class _KeyboardOverBar extends StatefulWidget {
  final Widget child;

  const _KeyboardOverBar({required this.child});

  @override
  State<_KeyboardOverBar> createState() => _KeyboardOverBarState();
}

class _KeyboardOverBarState extends State<_KeyboardOverBar> {
  /// How far the screen goes on below [child]: the bar, and the system's
  /// edge under it.
  double _below = 0;

  void _measure() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
    final below = max(0.0, MediaQuery.sizeOf(context).height - bottom);
    if ((below - _below).abs() > 0.5) setState(() => _below = below);
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    final media = MediaQuery.of(context);
    final keyboard = media.viewInsets.bottom;
    return MediaQuery(
      data: media.copyWith(
        viewInsets: media.viewInsets.copyWith(
          bottom: max(0.0, keyboard - _below),
        ),
      ),
      child: widget.child,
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
/// Settings. Tap for the build info.
class _VersionLine extends StatelessWidget {
  final VoidCallback onTap;

  const _VersionLine({required this.onTap});

  static const _gitHash = String.fromEnvironment(
    'GIT_HASH',
    defaultValue: 'dev',
  );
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
              copy.menu.version
                  .replaceAll('{version}', version)
                  .replaceAll('{hash}', _gitHash),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.end,
              style: t.mono(TextStyle(fontSize: t.size.small, color: t.muted)),
            ),
          ),
        );
      },
    );
  }
}
