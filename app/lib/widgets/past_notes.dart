/// The latest note from an earlier workout on a lift, on one line: when,
/// the set it was about, and as much of it as fits, with an arrow to every
/// note on the lift. Under the lift in hand on the workout page.
library;

import 'package:go_router/go_router.dart';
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

  /// The line opens every note on the lift (not from a dialog, which
  /// would stay over the page).
  final bool openAll;

  const PastNotes({
    super.key,
    required this.notes,
    this.inset = 16,
    this.openAll = true,
  });

  @override
  Widget build(BuildContext context) {
    if (notes.isEmpty) return const SizedBox.shrink();
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    // The latest only, on one line: when, the set, and as much of the note
    // as fits; the arrow at its end opens every note on the lift.
    final n = notes.first;
    final line = Row(
      children: [
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: Icon(AppIcons.note, size: t.size.small, color: t.muted),
        ),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text:
                      '${relativeDay(DateTime.fromMillisecondsSinceEpoch(n.atMs.toInt()))}'
                      ' · ',
                  style: TextStyle(color: t.muted),
                ),
                TextSpan(
                  text:
                      '${formatWeight(n.weight, unit, includeUnit: true)}'
                      ' × ${n.reps}',
                  style: t.mono(TextStyle(color: t.muted)),
                ),
                const TextSpan(text: '  '),
                TextSpan(text: n.text.replaceAll('\n', ' ')),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: t.size.small, color: t.text),
          ),
        ),
        if (openAll) Icon(AppIcons.forward, size: t.size.body, color: t.muted),
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, 0, inset, 0),
      child: openAll
          ? InkWell(
              onTap: () => context.push('/exercise/${n.exercise}/notes'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Semantics(
                  label: copy.workoutNotes.allNotes,
                  child: line,
                ),
              ),
            )
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: line,
            ),
    );
  }
}
