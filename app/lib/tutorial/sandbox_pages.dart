/// Around the workout tutorial's sandbox app: its pages open on a navigator
/// of its own, not the app's router, and what belongs to the person's real
/// workout or phone (its notices, its timers' notifications) stays out.
library;

import 'package:flutter/widgets.dart';

class SandboxPages extends InheritedWidget {
  /// Where the sandbox's pages open. Its bar sits beside it, as the app's
  /// does its own.
  final GlobalKey<NavigatorState> navigator;

  /// What a new note there has written in it, letter by letter.
  final String note;

  const SandboxPages({
    super.key,
    required this.navigator,
    required this.note,
    required super.child,
  });

  /// The sandbox [context] is in; null in the app itself.
  static SandboxPages? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SandboxPages>();

  @override
  bool updateShouldNotify(SandboxPages oldWidget) => false;
}
