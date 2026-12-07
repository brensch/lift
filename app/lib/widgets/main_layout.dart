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
import '../screens/history_screen.dart';
import '../screens/program_screen.dart';
import '../screens/progress_screen.dart';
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
      extendBody: wp.noteOpen,
      endDrawerEnableOpenDragGesture: false,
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
                        const MenuLifetime(),
                        // The pages, as rows like every other list in the app (the
                        // Settings page's): an icon, the name, a line under each.
                        FlatRow(
                          icon: AppIcons.progress,
                          large: true,
                          label: copy.menu.progress,
                          onTap: () {
                            Navigator.pop(context);
                            openProgress(context);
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
                          icon: AppIcons.maths,
                          large: true,
                          label: copy.menu.programme,
                          onTap: () {
                            Navigator.pop(context);
                            openProgram(context);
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
                          onTap: () => open('/report-bug'),
                        ),
                      ],
                    ),
                    // Settings as one more row along the bottom, and logging out
                    // in the corner beside it: red, and it asks before it does it.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: context.tokens.hairline),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: FlatRow(
                                  icon: AppIcons.settings,
                                  large: true,
                                  label: copy.menu.settings,
                                  onTap: () => open('/settings'),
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
                                  size: context.tokens.size.titleLg,
                                  color: colorScheme.error,
                                ),
                              ),
                            ],
                          ),
                          _VersionLine(
                            onTap: () {
                              Navigator.pop(context);
                              openBuildInfo(context);
                            },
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
          // Writing a note, the bar (the note, then the boxes and the
          // status box) is lifted over the keyboard and is most of the
          // screen: the page keeps its whole height under it (the body
          // goes behind the bar) rather than be squeezed into what's
          // left, and makes no room for the bar or the keyboard.
          final page = wp.noteOpen
              ? MediaQuery.removeViewInsets(
                  context: context,
                  removeBottom: true,
                  child: MediaQuery.removePadding(
                    context: context,
                    removeBottom: true,
                    child: menu,
                  ),
                )
              : menu;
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
      bottomNavigationBar: WorkoutBottomBar(
        key: ValueKey(wp.workout?.id ?? 'none'),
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
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              copy.menu.version
                  .replaceAll('{version}', version)
                  .replaceAll('{hash}', _gitHash),
              style: t.mono(TextStyle(fontSize: t.size.small, color: t.muted)),
            ),
          ),
        );
      },
    );
  }
}
