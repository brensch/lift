/// What the app has in hand that a screen waits on: a call into the core,
/// a call to the server, a page read before it opens, a route moving in or
/// out. Counted, nothing more: an end-to-end scenario waits until there is
/// none ([Busy.idle]) instead of sleeping for a while and hoping.
///
/// In the app it costs an increment and a decrement a call.
library;

import 'package:flutter/widgets.dart';

abstract final class Busy {
  static int _calls = 0;

  /// Calls under way: the core's, the server's, pages' reads.
  static int get calls => _calls;

  /// [work], counted while it runs.
  static Future<T> during<T>(Future<T> work) async {
    _calls++;
    try {
      return await work;
    } finally {
      _calls--;
    }
  }

  /// [work] counted until it settles, for a call that hands its future on
  /// (a gRPC call's): its errors are left to whoever awaits it.
  static void track(Future<Object?> work) {
    _calls++;
    work
        .then<void>((_) {}, onError: (Object _) {})
        .whenComplete(() => _calls--);
  }

  /// Nothing under way and no route moving.
  static bool get idle => _calls == 0 && !RouteMotion.moving;
}

/// Whether a route is moving in or out, for [Busy.idle]: every navigator
/// the app makes is watched by one of these.
class RouteMotion extends NavigatorObserver {
  /// Routes pushed or popped whose transition may still be running.
  static final Set<TransitionRoute<dynamic>> _watched = {};

  /// A route in or out of view that hasn't finished moving.
  static bool get moving {
    _watched.removeWhere((r) {
      final status = r.animation?.status;
      // Done coming in, gone out, or disposed: nothing left to watch.
      return status == null ||
          status == AnimationStatus.completed ||
          status == AnimationStatus.dismissed;
    });
    return _watched.isNotEmpty;
  }

  void _watch(Route<dynamic>? route) {
    if (route is TransitionRoute) _watched.add(route);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _watch(route);

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _watch(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _watch(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _watch(newRoute);
    _watch(oldRoute);
  }
}
