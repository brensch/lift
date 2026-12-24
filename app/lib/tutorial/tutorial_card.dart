/// What both walkthroughs draw over the app: the shade with holes where the
/// thing explained shows through, and the card beside it with the words and
/// the buttons.
library;

import 'dart:math';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';

/// The dim layer with [holes] the shape of what they show. It takes every
/// touch but those in [through], which reach the app under it.
class SpotlightPainter extends CustomPainter {
  final Color scrim;
  final List<RRect> holes;
  final List<Rect> through;

  SpotlightPainter({
    required this.scrim,
    required this.holes,
    this.through = const [],
  });

  @override
  void paint(Canvas canvas, Size size) {
    var shade = Path()..addRect(Offset.zero & size);
    for (final hole in holes) {
      shade = Path.combine(
        PathOperation.difference,
        shade,
        Path()..addRRect(hole),
      );
    }
    canvas.drawPath(shade, Paint()..color = scrim);
  }

  @override
  bool hitTest(Offset position) => !through.any((r) => r.contains(position));

  @override
  bool shouldRepaint(SpotlightPainter old) =>
      old.scrim != scrim || !listEquals(old.holes, holes);
}

/// The explanation with the controls: placed below the target when there
/// is room, otherwise above, never over it; centred when there is no
/// target to point at.
class TutorialCard extends StatelessWidget {
  final String? title;
  final String body;
  final Rect? target;
  final Rect bounds;

  /// The side the card sits on (the screen decides it once a step).
  final bool below;

  /// Leaves the walkthrough; null: no way to, it's over anyway.
  final VoidCallback? onSkip;

  /// At the card's right; none when the step waits for something done.
  final List<Widget> buttons;

  /// The room the card wants, its arrow included.
  final double needed;

  /// On the card itself, for measuring it.
  final Key? cardKey;

  const TutorialCard({
    super.key,
    this.title,
    required this.body,
    required this.target,
    required this.bounds,
    required this.below,
    required this.onSkip,
    required this.buttons,
    this.needed = usual,
    this.cardKey,
  });

  static const _margin = 12.0;
  static const _gap = 16.0;

  /// A title, three lines, the buttons.
  static const usual = 210.0;

  /// The arrow between the card and its target.
  static const arrow = 12.0;

  /// Whether the card fits under [target]: below unless the room there is
  /// short of what it needs and the room above is more.
  static bool fitsBelow(
    Rect target,
    Rect bounds,
    EdgeInsets padding, {
    double needed = usual,
  }) {
    final roomBelow =
        bounds.bottom - padding.bottom - _margin - (target.bottom + _gap);
    final roomAbove = target.top - _gap - padding.top - _margin;
    return roomBelow >= needed || roomBelow >= roomAbove;
  }

  @override
  Widget build(BuildContext context) {
    final card = KeyedSubtree(key: cardKey, child: _card(context));
    final t = target;
    final topSafe = MediaQuery.paddingOf(context).top + _margin;
    final bottomSafe = MediaQuery.paddingOf(context).bottom + _margin;
    if (t == null) {
      return Positioned(
        left: _margin,
        right: _margin,
        top: bounds.height * 0.3,
        child: card,
      );
    }
    final roomBelow = bounds.bottom - bottomSafe - (t.bottom + _gap);
    final roomAbove = t.top - _gap - topSafe;
    // A tall target on a short screen can leave less than the card needs
    // on either side; then the card creeps over the target's far edge by
    // the shortfall rather than clipping its text.
    final room = below ? roomBelow : roomAbove;
    final overlap = max(0.0, needed - room);
    // The arrow over the middle of the target, clear of the card's corners.
    const corner = 12.0;
    final arrowAt = min(
      max(corner, t.center.dx - _margin - arrow),
      bounds.width - 2 * _margin - 2 * arrow - corner,
    );
    return Positioned(
      left: _margin,
      right: _margin,
      top: below ? t.bottom + _gap - overlap : null,
      bottom: below ? null : bounds.height - (t.top - _gap) - overlap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: (room + overlap).clamp(needed, max(needed, 460.0)),
        ),
        // The arrow after the card either way, so it paints over the card's
        // border where they meet; laid out upwards when it points up.
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          verticalDirection: below
              ? VerticalDirection.up
              : VerticalDirection.down,
          children: [
            Flexible(child: card),
            Padding(
              padding: EdgeInsets.only(left: arrowAt),
              child: _Arrow(up: below),
            ),
          ],
        ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = context.tokens;
    final label = (Theme.of(context).textTheme.labelLarge ?? const TextStyle())
        .copyWith(fontWeight: t.weight.heavy);
    return Material(
      color: t.panel,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: cs.outline),
        borderRadius: t.brMd,
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (title case final title?) ...[
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: t.size.title,
                          fontWeight: t.weight.heavy,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    Text(
                      body,
                      style: TextStyle(
                        fontSize: t.size.bodyLg,
                        height: 1.4,
                        color: cs.onSurface.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (onSkip != null)
                  TextButton(
                    onPressed: onSkip,
                    style: TextButton.styleFrom(
                      foregroundColor: cs.onSurface.withValues(alpha: 0.55),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 40),
                    ),
                    child: Text(copy.tutorial.skip, style: label),
                  ),
                const SizedBox(width: 8),
                // The labels come from copy.yaml: a long one wraps inside
                // its button, and buttons that don't fit side by side go
                // onto a second line, rather than overflowing the card.
                Expanded(
                  child: DefaultTextStyle.merge(
                    textAlign: TextAlign.center,
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        outlinedButtonTheme: OutlinedButtonThemeData(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            textStyle: label,
                          ),
                        ),
                        filledButtonTheme: FilledButtonThemeData(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 40),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 8,
                            ),
                            textStyle: label,
                          ),
                        ),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: buttons,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  final bool up;
  const _Arrow({required this.up});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // The card's own colour and border, and a pixel over the card's edge so
    // its base covers the border there: one shape, not a tab on a box.
    return Transform.translate(
      offset: Offset(0, up ? 1 : -1),
      child: CustomPaint(
        size: const Size(2 * TutorialCard.arrow, TutorialCard.arrow),
        painter: _ArrowPainter(
          fill: context.tokens.panel,
          edge: cs.outline,
          up: up,
        ),
      ),
    );
  }
}

/// The popover's pointer, outlined on its two exposed sides so it reads as
/// part of the card.
class _ArrowPainter extends CustomPainter {
  final Color fill;
  final Color edge;
  final bool up;
  _ArrowPainter({required this.fill, required this.edge, required this.up});

  @override
  void paint(Canvas canvas, Size size) {
    final tip = Offset(size.width / 2, up ? 0 : size.height);
    final left = Offset(0, up ? size.height : 0);
    final right = Offset(size.width, up ? size.height : 0);
    // The fill runs past the base, over the card's border.
    final past = up ? 2.0 : -2.0;
    canvas.drawPath(
      Path()
        ..moveTo(left.dx, left.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(right.dx, right.dy)
        ..lineTo(right.dx, right.dy + past)
        ..lineTo(left.dx, left.dy + past)
        ..close(),
      Paint()..color = fill,
    );
    canvas.drawPath(
      Path()
        ..moveTo(left.dx, left.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(right.dx, right.dy),
      Paint()
        ..color = edge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_ArrowPainter old) =>
      old.fill != fill || old.edge != edge || old.up != up;
}
