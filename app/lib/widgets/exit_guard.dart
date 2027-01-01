/// Asking before back leaves the app.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../gen/copy.dart';
import 'workout_bar/workout_bottom_bar.dart' show workoutBarFolded;

/// Back with nothing left to go back to asks before it closes the app.
///
/// It goes on the shell's own page, in the root navigator. go_router offers
/// back to the shell's pages first, so only back from the lowest of them
/// gets here. On a page inside the shell it would not hold: Flutter takes
/// back only while the last word from the navigators says it can, and the
/// root has the last word whenever anything opens or closes over the shell
/// (the summary, any dialog), when Android closes the app without asking.
class ExitGuard extends StatelessWidget {
  final Widget child;

  const ExitGuard({super.key, required this.child});

  Future<void> _confirmExit(BuildContext context) async {
    // A change open in the workout bar leaves a small phone no room to ask.
    workoutBarFolded.value = true;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // While the bar is still folding.
        scrollable: true,
        title: Text(copy.startup.exitTitle),
        content: Text(copy.startup.exitBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(copy.startup.exitCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(copy.startup.exitConfirm),
          ),
        ],
      ),
    );
    workoutBarFolded.value = false;
    if (leave == true) await SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _confirmExit(context);
    },
    child: child,
  );
}
