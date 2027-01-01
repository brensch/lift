import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';

/// The dots under a day, on Home and in Schedule's calendar: one for each
/// workout, in the text's colour for one done and orange for one coming.
class DayMarks extends StatelessWidget {
  /// Whether each of the day's workouts is done, in the order they come.
  final List<bool> done;

  const DayMarks(this.done, {super.key});

  /// What today is filled with, in both.
  static Color today(ThemeSpec t) => t.surfaceHigh;

  static const double _size = 6;

  /// The most there is room for.
  static const _most = 3;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: _size,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        spacing: 3,
        children: [
          for (final done in done.take(_most))
            Container(
              width: _size,
              height: _size,
              decoration: BoxDecoration(
                color: done ? t.text : t.primary,
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    );
  }
}
