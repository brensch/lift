/// The touches that turn the figure, which the page under it doesn't get.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// Fingers on the figure: two are always its, and one is as soon as it goes
/// anywhere, before the page would scroll with it. One that stays is a tap.
class FigureHold extends OneSequenceGestureRecognizer {
  ValueChanged<PointerDownEvent>? onDown;
  ValueChanged<PointerMoveEvent>? onMove;
  ValueChanged<PointerEvent>? onUp;

  /// How far is more than a tap's wobble, and less than a page waits for.
  static const _moved = 6.0;

  final _from = <int, Offset>{};
  bool _ours = false;

  @override
  String get debugDescription => 'figure';

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _from[event.pointer] = event.localPosition;
    onDown?.call(event);
    if (_from.length > 1) _take();
  }

  void _take() {
    _ours = true;
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      if (!_ours) {
        final by = event.localPosition - _from[event.pointer]!;
        if (by.distance > _moved) _take();
      }
      if (_ours) onMove?.call(event);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _let(event.pointer, event);
      stopTrackingPointer(event.pointer);
    }
  }

  void _let(int pointer, PointerEvent event) {
    if (_from.remove(pointer) == null) return;
    onUp?.call(event);
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    _let(pointer, PointerCancelEvent(pointer: pointer));
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _ours = false;
    _from.clear();
  }
}
