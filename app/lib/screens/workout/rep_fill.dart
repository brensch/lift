/// The circle of a paced set filling from the bottom through each rep, a
/// step each second, full in the rep's last: how long is left of the one
/// being done. The watches do the same.
library;

import 'package:flutter/widgets.dart';

class RepFill extends StatelessWidget {
  /// How far up it is full, 0 to 1 (`Pace.fill`).
  final double fill;

  /// The circle empty, which takes the taps and is what is read out.
  final Widget empty;

  /// The same circle full.
  final Widget full;

  const RepFill({
    super.key,
    required this.fill,
    required this.empty,
    required this.full,
  });

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      empty,
      Positioned.fill(
        child: IgnorePointer(
          child: ExcludeSemantics(
            child: ClipRect(clipper: _FromBelow(fill), child: full),
          ),
        ),
      ),
    ],
  );
}

class _FromBelow extends CustomClipper<Rect> {
  final double fill;

  const _FromBelow(this.fill);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(0, size.height * (1 - fill), size.width, size.height);

  @override
  bool shouldReclip(_FromBelow old) => old.fill != fill;
}
