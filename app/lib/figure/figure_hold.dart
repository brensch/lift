/// Which touches on the figure are its own, and which scroll the page.
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';

/// Fingers on the figure: two are always its, and one is once it goes
/// sideways. One going up or down is left to scroll the page.
class FigureHold extends OneSequenceGestureRecognizer {
  ValueChanged<PointerDownEvent>? onDown;
  ValueChanged<PointerMoveEvent>? onMove;
  ValueChanged<PointerEvent>? onUp;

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
        if (by.dx.abs() > 6 && by.dx.abs() > by.dy.abs()) {
          _take();
        } else if (by.dy.abs() > kTouchSlop) {
          resolve(GestureDisposition.rejected);
          return;
        }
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
