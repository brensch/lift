import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';

/// How much of something is done, 0 to 1, as a thin bar across its room.
class WeekBar extends StatelessWidget {
  final double share;
  final Color fill;

  const WeekBar({super.key, required this.share, required this.fill});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: 5,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.surfaceHigh,
              borderRadius: t.brXs,
            ),
          ),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: share.clamp(0.0, 1.0),
            child: DecoratedBox(
              decoration: BoxDecoration(color: fill, borderRadius: t.brXs),
            ),
          ),
        ],
      ),
    );
  }
}
