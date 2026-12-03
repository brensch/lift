/// When a page has finished coming in: the moment heavy work can land
/// without a dropped frame showing in its transition.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';

/// Completes once [route] has finished its transition in (or been taken
/// away before it did); at once when it has none or it is already in.
/// Never later than [limit], so nothing waits on a route that stalls.
Future<void> transitionDone(
  ModalRoute<dynamic> route, {
  Duration limit = const Duration(seconds: 2),
}) {
  final animation = route.animation;
  if (animation == null || animation.status == AnimationStatus.completed) {
    return Future.value();
  }
  final done = Completer<void>();
  void listen(AnimationStatus status) {
    if (status.isAnimating) return;
    animation.removeStatusListener(listen);
    if (!done.isCompleted) done.complete();
  }

  animation.addStatusListener(listen);
  return done.future.timeout(
    limit,
    onTimeout: () {
      animation.removeStatusListener(listen);
    },
  );
}
