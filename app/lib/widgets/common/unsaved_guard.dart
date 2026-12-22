import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';

/// [child], a page of changes with a Save: while it is [edited], going back
/// asks before losing them. A page that has saved leaves with
/// `Navigator.pop`, which doesn't ask.
class UnsavedGuard extends StatelessWidget {
  final bool edited;
  final Widget child;

  const UnsavedGuard({super.key, required this.edited, required this.child});

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !edited,
    onPopInvokedWithResult: (didPop, result) async {
      if (didPop) return;
      final u = copy.unsaved;
      final leave = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(u.title),
          content: Text(u.body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(u.stay),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(u.leave),
            ),
          ],
        ),
      );
      if (leave == true && context.mounted) Navigator.pop(context, result);
    },
    child: child,
  );
}
