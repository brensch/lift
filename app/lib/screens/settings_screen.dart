import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';

import '../services/account_sync.dart';
import '../services/permissions_service.dart';
import '../theme/app_theme.dart';
import '../theme/dark_mode.dart';
import 'program/rule_fields.dart';
import 'tap_feel_screen.dart';
import '../theme/theme_spec.dart';
import '../widgets/body/body_figure_picker.dart';
import '../widgets/common/flat.dart';
import 'maths_screen.dart';
import 'tutorial_screen.dart';
import '../theme/app_icons.dart';
import 'app_icon_screen.dart';
import 'build_info_screen.dart';
import 'changelog_screen.dart';
import 'debug_logs_screen.dart';
import 'debug_notifications_screen.dart';
import 'passkeys_screen.dart';

/// The pages Settings opens, each a group of its rows.
enum SettingsGroup {
  /// Making it yours: the weight unit, and how the plates, the icon and
  /// the rest's end look and sound.
  personalise,

  /// What the phone lets the app do.
  permissions,

  /// How the app works: the walkthrough again, and how a workout's
  /// calories are counted.
  learn,
  account,
  behind;

  String get path => '/settings/$name';

  String get title => switch (this) {
    personalise => copy.settings.personalise,
    permissions => copy.permissions.heading,
    learn => copy.learn.heading,
    account => copy.settings.account,
    behind => copy.settings.behind,
  };

  IconData get icon => switch (this) {
    personalise => AppIcons.palette,
    permissions => AppIcons.check,
    learn => AppIcons.tutorial,
    account => AppIcons.key,
    behind => AppIcons.debug,
  };
}

/// Settings, from the menu: the phone's settings for the notifications, and
/// a row for each group of the rest, opening its page.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.settings.title)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FlatRow(
            icon: AppIcons.notifyOn,
            label: copy.notifications.title,
            // The phone's own page: each kind is listed there, with its switch.
            onTap: PermissionsService.instance.openNotifications,
          ),
          for (final group in SettingsGroup.values)
            FlatRow(
              icon: group.icon,
              label: group.title,
              trailing: group == SettingsGroup.permissions
                  ? const _PermissionsMissing()
                  : null,
              onTap: () => context.push(group.path),
            ),
        ],
      ),
    );
  }
}

/// How many permissions the phone has off, with a dot: nothing when none.
class _PermissionsMissing extends StatelessWidget {
  const _PermissionsMissing();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final permissions = PermissionsService.instance;
    return ListenableBuilder(
      listenable: permissions,
      builder: (context, _) {
        final missing = AppPermission.values
            .where((p) => permissions.stateOf(p) == PermissionState.off)
            .length;
        if (missing == 0) return const SizedBox.shrink();
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: t.primary,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              copy.permissions.missing.replaceAll('{count}', '$missing'),
              style: TextStyle(fontSize: t.size.small, color: t.muted),
            ),
          ],
        );
      },
    );
  }
}

/// One group's page ([SettingsGroup]).
class SettingsGroupScreen extends StatelessWidget {
  final SettingsGroup group;
  const SettingsGroupScreen({super.key, required this.group});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final c = copy.settings;
    return Scaffold(
      appBar: AppBar(title: PageTitle(group.title)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: switch (group) {
          SettingsGroup.personalise => [
            FlatRow(
              icon: AppIcons.weightUnit,
              label: c.weightUnit,
              subtitle: isMetricUnit(settings.weightUnit)
                  ? c.kilograms
                  : c.pounds,
              onTap: () => _showWeightUnitPicker(context, settings),
            ),
            ValueListenableBuilder(
              valueListenable: DarkMode.chosen,
              builder: (context, mode, _) => FlatRow(
                icon: AppIcons.moon,
                label: c.darkMode,
                subtitle: _modeName(mode),
                onTap: () => _pickDarkMode(context, mode),
              ),
            ),
            FlatRow(
              icon: AppIcons.bodyWeight,
              label: c.body,
              subtitle: c.bodySub,
              chevron: false,
              trailing: const BodyFigurePicker(),
            ),
            FlatRow(
              icon: AppIcons.palette,
              label: c.plateColours,
              subtitle: c.plateColoursSub,
              onTap: () => context.push('/settings/plate-colors'),
            ),
            FlatRow(
              icon: AppIcons.appIcon,
              label: copy.appIcon.title,
              subtitle: copy.appIcon.settingsSub,
              onTap: () => openAppIcon(context),
            ),
            FlatRow(
              icon: AppIcons.notifications,
              label: c.sound,
              subtitle: c.soundSub,
              onTap: () => context.push('/sound-settings'),
            ),
            FlatRow(
              icon: AppIcons.lightning,
              label: c.tapFeel,
              subtitle: c.tapFeelSub,
              onTap: () => openTapFeel(context),
            ),
          ],
          SettingsGroup.permissions => const [_PermissionRows()],
          SettingsGroup.learn => [
            FlatRow(
              icon: AppIcons.tutorial,
              label: copy.learn.tutorial,
              subtitle: copy.learn.tutorialSub,
              onTap: () => openTutorial(context),
            ),
            FlatRow(
              icon: AppIcons.maths,
              label: copy.learn.maths,
              subtitle: copy.learn.mathsSub,
              onTap: () => _push(context, 'maths', const MathsScreen()),
            ),
          ],
          SettingsGroup.account => [
            FlatRow(
              icon: AppIcons.cloud,
              label: c.sync,
              subtitle: _syncLabel(context.watch<AccountSync>()),
            ),
            FlatRow(
              icon: AppIcons.key,
              label: c.passkeys,
              subtitle: c.passkeysSub,
              onTap: () => openPasskeys(context),
            ),
            // The same page as the menu's Import/Export row.
            FlatRow(
              icon: AppIcons.download,
              label: copy.menu.importExport,
              subtitle: c.importExportSub,
              onTap: () => context.push('/data'),
            ),
          ],
          SettingsGroup.behind => [
            FlatRow(
              icon: AppIcons.history,
              label: copy.changelog.title,
              subtitle: copy.changelog.sub,
              onTap: () => openChangelog(context),
            ),
            FlatRow(
              icon: AppIcons.debug,
              label: c.debug,
              subtitle: c.debugSub,
              onTap: () => openDebugNotifications(context),
            ),
            FlatRow(
              icon: AppIcons.article,
              label: c.logs,
              subtitle: c.logsSub,
              onTap: () => openDebugLogs(context),
            ),
            FlatRow(
              icon: AppIcons.info,
              label: c.buildInfo,
              subtitle: c.buildInfoSub,
              onTap: () => openBuildInfo(context),
            ),
          ],
        },
      ),
    );
  }

  static String _modeName(ThemeMode mode) => switch (mode) {
    ThemeMode.system => copy.settings.darkModePhone,
    ThemeMode.dark => copy.settings.darkModeOn,
    ThemeMode.light => copy.settings.darkModeOff,
  };

  static Future<void> _pickDarkMode(BuildContext context, ThemeMode now) async {
    final picked = await askChoice(
      context,
      copy.settings.darkMode,
      selected: now,
      options: [
        for (final mode in [ThemeMode.system, ThemeMode.dark, ThemeMode.light])
          (mode, _modeName(mode), ''),
      ],
    );
    if (picked != null) await DarkMode.choose(picked);
  }

  Future<void> _showWeightUnitPicker(
    BuildContext context,
    SettingsProvider settings,
  ) async {
    final choice = await showModalBottomSheet<WeightUnit>(
      context: context,
      routeSettings: const RouteSettings(name: 'sheet/weight-unit'),
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTheme.sheetHandle(context),
              ListTile(
                title: Text(copy.settings.pounds),
                subtitle: Text(copy.settings.poundsSub),
                trailing: settings.weightUnit == WeightUnit.WEIGHT_UNIT_LB
                    ? const Icon(AppIcons.check)
                    : null,
                onTap: () => Navigator.pop(context, WeightUnit.WEIGHT_UNIT_LB),
              ),
              ListTile(
                title: Text(copy.settings.kilograms),
                subtitle: Text(copy.settings.kilogramsSub),
                trailing: settings.weightUnit == WeightUnit.WEIGHT_UNIT_KG
                    ? const Icon(AppIcons.check)
                    : null,
                onTap: () => Navigator.pop(context, WeightUnit.WEIGHT_UNIT_KG),
              ),
            ],
          ),
        ),
      ),
    );
    if (choice != null) {
      await settings.updateWeightUnit(choice);
      // The core plans in the account's unit: replan home in the new one.
      if (context.mounted) await context.read<WorkoutProvider>().refreshHome();
    }
  }

  /// [page] over everything, named [name] for the page tracker.
  static void _push(BuildContext context, String name, Widget page) {
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: name),
        builder: (_) => page,
      ),
    );
  }

  /// Where the server's copy of the account is up to.
  static String _syncLabel(AccountSync sync) {
    final c = copy.settings;
    final waiting = sync.unsynced;
    final label = sync.connected
        ? (waiting == 0 ? c.syncUpToDate : c.syncSending)
        : (waiting == 0 ? c.syncOffline : c.syncOfflineWaiting);
    return label.replaceAll('{n}', '$waiting');
  }
}

/// Each permission the phone has a say on, on or off; a tap on one that's
/// off turns it on (its prompt, or its settings page). Read again whenever
/// the app comes back to the front.
class _PermissionRows extends StatelessWidget {
  const _PermissionRows();

  @override
  Widget build(BuildContext context) {
    final permissions = PermissionsService.instance;
    final c = copy.permissions;
    return ListenableBuilder(
      listenable: permissions,
      builder: (context, _) {
        final rows = [
          for (final (p, icon, label, sub) in [
            (
              AppPermission.notifications,
              AppIcons.notifications,
              c.notifications,
              c.notificationsSub,
            ),
            (
              AppPermission.liveUpdates,
              AppIcons.notifications,
              c.liveUpdates,
              c.liveUpdatesSub,
            ),
            (
              AppPermission.exactAlarms,
              AppIcons.timer,
              c.exactAlarms,
              c.exactAlarmsSub,
            ),
            (AppPermission.health, AppIcons.heart, c.health, c.healthSub),
          ])
            if (permissions.stateOf(p) != PermissionState.unknown)
              FlatRow(
                icon: icon,
                label: label,
                subtitle: permissions.stateOf(p) == PermissionState.on
                    ? '$sub · ${c.on}'
                    : '$sub · ${c.off}',
                onTap: permissions.stateOf(p) == PermissionState.on
                    ? null
                    : () => permissions.fix(p),
              ),
        ];
        if (rows.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: rows,
        );
      },
    );
  }
}
