import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../dialogs/confirm_dialog.dart';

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
      final leave = await confirmDialog(
        context,
        title: u.title,
        body: u.body,
        confirm: u.leave,
        cancel: u.stay,
        gentle: true,
      );
      if (leave && context.mounted) Navigator.pop(context, result);
    },
    child: child,
  );
}
