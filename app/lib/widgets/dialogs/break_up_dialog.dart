/// Asked when you change the shape of a workout that follows a partner's:
/// break up and make the change, or keep following and leave it.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';

/// Whether to break up with [username]. Dismissing it keeps following.
Future<bool> breakUpDialog(BuildContext context, String username) async {
  final f = copy.follow;
  return await showDialog<bool>(
        context: context,
        useRootNavigator: true,
        builder: (ctx) => AlertDialog(
          content: Text(f.breakUpBody.replaceAll('{username}', username)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(f.keepFollowing),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(f.breakUp),
            ),
          ],
        ),
      ) ??
      false;
}
