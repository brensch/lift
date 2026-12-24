/// Around the workout tutorial's sandbox app: its pages open on a navigator
/// of its own, not the app's router, and what belongs to the person's real
/// workout or phone (its notices, its timers' notifications) stays out.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';

import 'tutorial_target.dart';

class SandboxPages extends InheritedWidget {
  /// Where the sandbox's pages open. Its bar sits beside it, as the app's
  /// does its own.
  final GlobalKey<NavigatorState> navigator;

  /// What a new note there has written in it, letter by letter.
  final String note;

  /// While the workout page has words written on it: room for them.
  final ValueListenable<bool> labelled;

  const SandboxPages({
    super.key,
    required this.navigator,
    required this.note,
    required this.labelled,
    required super.child,
  });

  /// The sandbox [context] is in; null in the app itself.
  static SandboxPages? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SandboxPages>();

  @override
  bool updateShouldNotify(SandboxPages oldWidget) => false;
}

/// Room on the sandbox's workout page for the words written on it, [height]
/// tall while they are ([SandboxPages.labelled]) and nothing after.
class LabelGap extends StatelessWidget {
  final String id;
  final double height;

  const LabelGap({super.key, required this.id, required this.height});

  @override
  Widget build(BuildContext context) {
    final sandbox = SandboxPages.maybeOf(context);
    if (sandbox == null) return const SizedBox.shrink();
    return ValueListenableBuilder(
      valueListenable: sandbox.labelled,
      builder: (context, labelled, _) => TutorialTarget(
        id: id,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          width: double.infinity,
          height: labelled ? height : 0,
        ),
      ),
    );
  }
}
