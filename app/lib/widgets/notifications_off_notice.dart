/// Above the workout while notifications are off: the lock screen shows no
/// workout and no rest alert, and this says why, with a way to turn them on.
/// "Not now" hides it until the app is next opened.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../services/permissions_service.dart';
import '../theme/theme_spec.dart';

class NotificationsOffNotice extends StatefulWidget {
  const NotificationsOffNotice({super.key});

  @override
  State<NotificationsOffNotice> createState() => _NotificationsOffNoticeState();
}

class _NotificationsOffNoticeState extends State<NotificationsOffNotice> {
  /// Hidden for the rest of this run of the app.
  static bool _dismissed = false;

  @override
  Widget build(BuildContext context) {
    final permissions = PermissionsService.instance;
    return ListenableBuilder(
      listenable: permissions,
      builder: (context, _) {
        final off =
            permissions.stateOf(AppPermission.notifications) ==
            PermissionState.off;
        if (!off || _dismissed) return const SizedBox.shrink();
        final t = context.tokens;
        final c = copy.permissions;
        return Material(
          color: t.panel,
          shape: Border(bottom: BorderSide(color: t.primary, width: 2)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(c.workoutNotice, style: TextStyle(color: t.text)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => setState(() => _dismissed = true),
                      child: Text(c.workoutNoticeDismiss),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () =>
                          permissions.fix(AppPermission.notifications),
                      child: Text(c.workoutNoticeFix),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
