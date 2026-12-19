import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart';
import '../logic/weight_units.dart';
import '../providers/auth_provider.dart';
import '../providers/body_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';

import '../services/account_sync.dart';
import '../services/due_reminder.dart';
import '../services/permissions_service.dart';
import '../theme/app_theme.dart';
import 'tap_feel_screen.dart';
import '../widgets/common/flat.dart';
import '../widgets/dialogs/body_weight_sheet.dart';
import 'maths_screen.dart';
import 'tutorial_screen.dart';
import '../theme/app_icons.dart';
import 'app_icon_screen.dart';
import 'build_info_screen.dart';
import 'debug_logs_screen.dart';
import 'debug_notifications_screen.dart';
import 'passkeys_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final bodyWeight = context.watch<BodyProvider>();
    final c = copy.settings;
    final unitLabel = isMetricUnit(settings.weightUnit)
        ? c.kilograms
        : c.pounds;
    final bodyWeightLabel = bodyWeight.kg > 0
        ? bodyWeightText(bodyWeight.kg, settings.weightUnit)
        : c.bodyWeightNotSet;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: ListView(
        // A pixel on top: room for the first heading band's top line.
        padding: const EdgeInsets.only(top: 1, bottom: 24),
        children: [
          FlatHeading(c.youHeading),
          FlatRow(
            icon: AppIcons.bodyWeight,
            label: c.bodyWeight,
            subtitle: bodyWeightLabel,
            trailing: IconButton(
              icon: const Icon(AppIcons.refresh),
              tooltip: c.bodyWeightSync,
              onPressed: () => _syncBodyWeightFromHealth(
                context,
                bodyWeight,
                settings.weightUnit,
              ),
            ),
            onTap: () => enterBodyWeight(context),
          ),
          FlatRow(
            icon: AppIcons.weightUnit,
            label: c.weightUnit,
            subtitle: unitLabel,
            onTap: () => _showWeightUnitPicker(context, settings),
          ),
          // Making it yours: how the plates, the icon and the rest's end
          // look and sound.
          FlatHeading(c.personaliseHeading),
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
          const _ReminderRow(),
          const _PermissionRows(),
          // How the app works: the walkthrough again, and how a workout's
          // calories are counted.
          FlatHeading(copy.learn.heading),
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
          FlatHeading(c.accountHeading),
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
          FlatHeading(c.behindHeading),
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
      ),
    );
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

  Future<void> _syncBodyWeightFromHealth(
    BuildContext context,
    BodyProvider bodyWeight,
    WeightUnit unit,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final synced = await bodyWeight.syncFromHealth(ask: true);
    if (!context.mounted) return;
    final message = switch (synced) {
      BodyWeightSynced(:final kg) => copy.settings.bodyWeightSynced.replaceAll(
        '{weight}',
        bodyWeightText(kg, unit),
      ),
      BodyWeightYoursIsNewer(:final kg) =>
        copy.settings.bodyWeightYoursNewer.replaceAll(
          '{weight}',
          bodyWeightText(kg, unit),
        ),
      BodyWeightNotInHealth() => copy.settings.bodyWeightNotFound,
      BodyWeightSyncFailed() => copy.settings.bodyWeightSyncFailed,
    };
    messenger.showSnackBar(SnackBar(content: Text(message)));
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
          children: [FlatHeading(c.heading), ...rows],
        );
      },
    );
  }
}

/// The reminder when the next workout is due, on or off.
class _ReminderRow extends StatefulWidget {
  const _ReminderRow();

  @override
  State<_ReminderRow> createState() => _ReminderRowState();
}

class _ReminderRowState extends State<_ReminderRow> {
  bool _on = DueReminder.on;

  @override
  Widget build(BuildContext context) => FlatRow(
    icon: AppIcons.clock,
    label: copy.next.remind,
    subtitle: copy.next.remindSub,
    trailing: Switch(
      value: _on,
      onChanged: (on) {
        setState(() => _on = on);
        unawaited(
          DueReminder.setEnabled(on, context.read<WorkoutProvider>().home),
        );
      },
    ),
  );
}
