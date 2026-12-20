/// Settings → Notifications: every kind of notification the app shows, and
/// whether the phone lets it. The phone's own settings hold the switches:
/// a row opens its kind's page there, the last row the app's.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../services/notification_kinds.dart';
import '../services/permissions_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'open_loaded.dart';

/// Open the page with the phone's say on each kind read ([openLoaded]).
Future<void> openNotifications(BuildContext context) =>
    openLoaded(context, '/settings/notifications', NotificationKinds.states);

class NotificationsScreen extends StatefulWidget {
  final Map<NotificationKind, bool>? loaded;
  const NotificationsScreen({super.key, this.loaded});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen>
    with WidgetsBindingObserver {
  late Map<NotificationKind, bool> _on = widget.loaded ?? const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.loaded == null) unawaited(_read());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Back from the phone's settings: what was changed there.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_read());
  }

  Future<void> _read() async {
    final on = await NotificationKinds.states();
    if (mounted) setState(() => _on = on);
  }

  static IconData _icon(NotificationKind k) => switch (k) {
    NotificationKind.status => AppIcons.workout,
    NotificationKind.rest => AppIcons.timer,
    NotificationKind.timer => AppIcons.hourglass,
    NotificationKind.due => AppIcons.clock,
    NotificationKind.friends => AppIcons.multiplayer,
    NotificationKind.requests => AppIcons.add,
    NotificationKind.changes => AppIcons.program,
    NotificationKind.replies => AppIcons.quotes,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.notifications;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: ListenableBuilder(
        listenable: PermissionsService.instance,
        builder: (context, _) {
          final allOff =
              PermissionsService.instance.stateOf(
                AppPermission.notifications,
              ) ==
              PermissionState.off;
          Widget? state(NotificationKind k) {
            final on = _on[k];
            if (on == null) return null;
            final showing = on && !allOff;
            return Text(
              showing ? c.kindOn : c.kindOff,
              style: TextStyle(
                fontSize: t.size.body,
                color: showing ? t.text : t.muted,
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              // Off for the whole app: none shows, whatever its own switch.
              if (allOff)
                FlatRow(
                  icon: AppIcons.notifyOff,
                  label: c.allOff,
                  subtitle: c.allOffSub,
                  onTap: () => PermissionsService.instance.fix(
                    AppPermission.notifications,
                  ),
                ),
              for (final k in NotificationKind.values)
                FlatRow(
                  icon: _icon(k),
                  label: k.label,
                  subtitle: k.description,
                  trailing: state(k),
                  onTap: _on.containsKey(k)
                      ? () => NotificationKinds.openSettings(k)
                      : null,
                ),
              FlatRow(
                icon: AppIcons.settings,
                label: c.phoneSettings,
                subtitle: c.phoneSettingsSub,
                onTap: NotificationKinds.openSettings,
              ),
            ],
          );
        },
      ),
    );
  }
}
