/// A title as large as it can be with all of it there: a long name is smaller,
/// or on more lines, before any of it is left out.
library;

import 'package:material_ui/material_ui.dart';

class FittedTitle extends StatelessWidget {
  final List<InlineSpan> children;

  /// All but its size.
  final TextStyle style;

  /// What is tried in turn: a text size, and the most lines at it. Past the
  /// last one it is cut off.
  final List<(double, int)> sizes;

  FittedTitle(
    String text, {
    super.key,
    required this.style,
    required this.sizes,
  }) : children = [TextSpan(text: text)];

  const FittedTitle.rich({
    super.key,
    required this.children,
    required this.style,
    required this.sizes,
  });

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    TextSpan at(double size) => TextSpan(
      style: base.copyWith(fontSize: size),
      children: children,
    );
    return LayoutBuilder(
      builder: (context, box) {
        bool fits((double, int) one) {
          final (size, lines) = one;
          final painter = TextPainter(
            text: at(size),
            maxLines: lines,
            textDirection: direction,
            textScaler: scaler,
          )..layout(maxWidth: box.maxWidth);
          // A word wider than the line would be broken in two.
          final all =
              !painter.didExceedMaxLines &&
              painter.minIntrinsicWidth <= box.maxWidth;
          painter.dispose();
          return all;
        }

        final (size, lines) = sizes.firstWhere(fits, orElse: () => sizes.last);
        return Text.rich(
          at(size),
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
        );
      },
    );
  }
}
