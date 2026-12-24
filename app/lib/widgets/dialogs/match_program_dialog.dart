/// Asked as a workout is saved, when it was changed on the way: whether the
/// programme's own is to be like it from now on. It says what would change,
/// the way a change sent by someone is said.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../theme/theme_spec.dart';
import '../change_card.dart';

/// Whether to change the programme; null when put away, the workout not
/// saved yet.
Future<bool?> askMatchProgram(
  BuildContext context,
  MatchProgramResponse match,
) => showDialog<bool>(
  context: context,
  builder: (dialog) {
    final t = dialog.tokens;
    final c = copy.matchProgram;
    Widget label(String text) =>
        FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 20, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Text(
                  c.title.replaceAll('{workout}', match.workoutName),
                  style: TextStyle(
                    fontSize: t.size.titleLg,
                    fontWeight: t.weight.heavy,
                    color: t.text,
                  ),
                ),
                for (final line in [c.body, ...match.lines])
                  Text(
                    line,
                    style: TextStyle(fontSize: t.size.body, color: t.muted),
                  ),
              ],
            ),
          ),
          Divider(height: 1, thickness: 1, color: t.hairline),
          Flexible(
            child: SingleChildScrollView(
              child: ChangeRows(Change(steps: [match.step])),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(dialog, false),
                      child: label(c.no),
                    ),
                  ),
                ),
                Expanded(
                  child: SizedBox(
                    height: 48,
                    // As quiet as the other: neither is the one to tap.
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(dialog, true),
                      child: label(c.yes),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  },
);
