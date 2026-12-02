/// Notes from earlier workouts on a lift: when, the set they were about,
/// and what was written. Under the lift in hand on the workout page, and
/// over the box where a note on one of its sets is written.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';

class PastNotes extends StatelessWidget {
  final List<PastNote> notes;

  /// The left and right margin.
  final double inset;

  const PastNotes({super.key, required this.notes, this.inset = 16});

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, 4, inset, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(copy.workoutNotes.pastHeading, style: t.label()),
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2, right: 6),
                    child: Icon(
                      AppIcons.note,
                      size: t.size.small,
                      color: t.muted,
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text:
                                '${relativeDay(DateTime.fromMillisecondsSinceEpoch(n.at.toInt() * 1000))}'
                                ' · ${formatWeight(n.weight, unit, includeUnit: true)}'
                                ' × ${n.reps}  ',
                            style: TextStyle(color: t.muted),
                          ),
                          TextSpan(text: n.text),
                        ],
                      ),
                      style: TextStyle(fontSize: t.size.small, color: t.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
