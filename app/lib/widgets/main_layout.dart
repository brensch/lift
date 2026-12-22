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
import '../screens/changelog_screen.dart';

/// The shell every signed-in page sits in: the menu (a drawer from the
/// right) and the banner for a join request. It has no bar of its own; the
/// workout's bar is under the whole app (`WorkoutBarFrame`). Home (or the live workout) is the
/// one page at the bottom of the stack, with the menu button; the menu
/// pushes its pages over it, and each has a title bar with a back arrow.
class MainLayout extends StatelessWidget {
  final Widget child;

  const MainLayout({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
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
                          icon: AppIcons.quotes,
                          large: true,
                          label: copy.menu.motivation,
                          onTap: () {
                            Navigator.pop(context);
                            openQuotes(context);
                          },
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
                                openChangelog(context);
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
          final page = menu;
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
