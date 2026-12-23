/// A set, drawn as a circle with a number in it: the whole of logging a
/// workout. Tap the up-next circle to start the set, tap it again when it is
/// done (every rep), and once more for each rep you missed.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../theme/theme_spec.dart';

/// What a circle shows. The number is the target until the set is done,
/// then the reps logged.
enum SetCircleState {
  /// Still to do.
  pending,

  /// The set to do next: a ring in the workout's state colour.
  next,

  /// Started and not done: filled.
  lifting,

  /// Done, every rep.
  full,

  /// Done, short of the target.
  short,

  /// Done with no reps.
  zero,

  /// A warmup skipped or moved past: a dash. It can still be started.
  skipped,
}

class SetCircle extends StatelessWidget {
  final int number;
  final SetCircleState state;

  /// Shown instead of [number]: "?" while the weight isn't known yet.
  final String? text;

  /// Drawn as an outline whatever its state: a paced set counting in.
  final bool outlined;

  /// What a screen reader says of it; its number when not given.
  final String? line;

  /// A warmup: quieter, no progression rides on it.
  final bool small;

  final VoidCallback? onTap;

  /// A long press (an as-many-as-you-can set's way back down).
  final VoidCallback? onLongPress;

  /// The up-next ring's colour: the workout's current state (blue resting,
  /// pink yapping, orange otherwise).
  final Color? nextColor;

  const SetCircle({
    super.key,
    required this.number,
    required this.state,
    this.text,
    this.outlined = false,
    this.line,
    this.small = false,
    this.onTap,
    this.onLongPress,
    this.nextColor,
  });

  /// Every circle is this size; a row with more than fit scrolls. Big
  /// enough to hit mid-set, small enough that two exercises fit a phone.
  static const double diameter = 54;

  /// The outline's width, drawn inside the edge (the up-next ring is
  /// [outlineNext]).
  static const double outline = 1.5;
  static const double outlineNext = 2;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    const size = SetCircle.diameter;
    final (fill, ring, ink) = switch (state) {
      SetCircleState.pending => (Colors.transparent, t.outline, t.muted),
      SetCircleState.next => (
        Colors.transparent,
        nextColor ?? t.primary,
        nextColor ?? t.primary,
      ),
      SetCircleState.lifting when outlined => (
        Colors.transparent,
        t.lifting,
        t.lifting,
      ),
      SetCircleState.lifting => (t.lifting, t.lifting, t.inkOn(t.lifting)),
      SetCircleState.full => (t.text, t.text, t.background),
      SetCircleState.short => (t.short, t.short, t.inkOn(t.short)),
      SetCircleState.zero => (Colors.transparent, t.short, t.short),
      SetCircleState.skipped => (Colors.transparent, t.hairline, t.muted),
    };
    final quiet = small && state == SetCircleState.pending;
    const shape = CircleBorder();

    return Semantics(
      button: onTap != null,
      label: line ?? '$number',
      excludeSemantics: line != null,
      onTap: onTap,
      onLongPress: onLongPress,
      onLongPressHint: onLongPress == null ? null : copy.setEdit.hint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: fill,
            shape: shape.copyWith(
              side: BorderSide(
                color: quiet ? ring.withValues(alpha: 0.6) : ring,
                width: state == SetCircleState.next
                    ? SetCircle.outlineNext
                    : SetCircle.outline,
              ),
            ),
          ),
          // "120s" in a circle sized for "12": the longer ones shrink.
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 7),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                text ?? (state == SetCircleState.skipped ? '–' : '$number'),
                maxLines: 1,
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.titleLg,
                    fontWeight: t.weight.bold,
                    color: ink,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
