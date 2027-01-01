/// One of the person's muscle groups opened up, in the list's place beside
/// the body: how full its last 7 days are, what each muscle in it got, and
/// what those sets came from. A tap on a muscle picks it out on the figure
/// and in where the sets came from.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercises.dart';
import '../../logic/muscles.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/dialogs/weight_adjust_sheet.dart' show addLifts;
import '../../widgets/exercise_picker.dart';
import '../../widgets/lift_guide.dart' show showLiftInfo;
import '../../widgets/week_bar.dart';
import 'groups_to_arrange.dart' show PartHeading;

class MuscleGroupPanel extends StatelessWidget {
  final GetMuscleGroupResponse loaded;

  /// The muscle picked out; none when null.
  final String? focus;
  final ValueChanged<String?> onFocus;

  const MuscleGroupPanel({
    super.key,
    required this.loaded,
    required this.focus,
    required this.onFocus,
  });

  @override
  Widget build(BuildContext context) {
    final c = copy.muscleGroups;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _head(context),
        for (final m in _ordered(loaded)) _muscle(context, m),
        if (loaded.shortOf.isNotEmpty)
          FlatRow(
            key: const Key('find-exercises'),
            icon: AppIcons.search,
            label: c.find,
            chevron: false,
            onTap: () => _find(context, loaded.shortOf),
          ),
        PartHeading(
          focus == null
              ? c.from
              : c.fromOne.replaceAll('{muscle}', Muscles.name(focus!)),
        ),
        ..._sources(context),
      ],
    );
  }

  /// How full it is, and how long until it has recovered.
  Widget _head(BuildContext context) {
    final t = context.tokens;
    final c = copy.muscleGroups;
    final standing = loaded.standing;
    return FlatSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            percentText(standing.completion),
            style: TextStyle(
              fontSize: t.size.display,
              fontWeight: t.weight.bold,
              height: 1.1,
              color: t.primaryText,
            ),
          ),
          if (standing.hoursLeft > 0) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                const StripeKey(),
                const SizedBox(width: 8),
                Expanded(
                  child: Text.rich(
                    t.figuresIn(
                      c.recovering.replaceAll('{n}', '${standing.hoursLeft}'),
                      TextStyle(fontSize: t.size.body, color: t.text),
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (loaded.muscles.every((m) => Muscles.of(m.id)?.deep ?? false)) ...[
            const SizedBox(height: 8),
            Text(
              c.allDeep,
              style: TextStyle(fontSize: t.size.small, color: t.muted),
            ),
          ],
        ],
      ),
    );
  }

  /// Least done first, then as the group has them.
  static List<MuscleStanding> _ordered(GetMuscleGroupResponse loaded) {
    final all = loaded.muscles.indexed.toList()
      ..sort((a, b) {
        final least = a.$2.sets.compareTo(b.$2.sets);
        return least != 0 ? least : a.$1.compareTo(b.$1);
      });
    return [for (final (_, m) in all) m];
  }

  /// The exercises that work the muscles [short] of sets: to add to the workout under way, or
  /// with none to look at.
  Future<void> _find(BuildContext context, List<MuscleWeight> short) {
    final wp = context.read<WorkoutProvider>();
    return showExercisePicker(
      context: context,
      title: copy.muscleGroups.findTitle,
      shortOf: short,
      already: {for (final b in wp.exerciseBlocks) b.exercise},
      onAdd: wp.hasActiveWorkout
          ? (picked) => unawaited(addLifts(context, wp, picked))
          : null,
      next: wp.setOptions,
    );
  }

  Widget _muscle(BuildContext context, MuscleStanding m) {
    final t = context.tokens;
    final picked = m.id == focus;
    final none = m.sets <= 0;
    final number = t.mono(
      TextStyle(
        fontSize: t.size.bodyLg,
        fontWeight: t.weight.bold,
        color: none ? t.muted : t.text,
      ),
    );
    return Semantics(
      selected: picked,
      child: Material(
        color: picked ? t.primary.withValues(alpha: 0.08) : Colors.transparent,
        child: InkWell(
          key: Key('group-muscle-${m.id}'),
          onTap: () => onFocus(picked ? null : m.id),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: FlatSection.margin,
              vertical: 12,
            ),
            decoration: BoxDecoration(border: RowLines(t.hairline)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        Muscles.name(m.id),
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                          color: none ? t.muted : t.text,
                        ),
                      ),
                    ),
                    if (m.hoursLeft > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        '${m.hoursLeft}h',
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.small,
                            fontWeight: t.weight.bold,
                            color: t.muted,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 12),
                    Text.rich(
                      TextSpan(
                        text: setsText(m.sets),
                        style: number,
                        children: [
                          TextSpan(
                            text: '/${loaded.group.targetLow}',
                            style: TextStyle(
                              fontSize: t.size.small,
                              color: t.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                WeekBar(share: m.completion, striped: m.hoursLeft > 0),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// The exercises behind the sets: with a muscle picked out, those that
  /// worked it, and what each counted for it.
  List<Widget> _sources(BuildContext context) {
    final t = context.tokens;
    final c = copy.muscleGroups;
    double counted(GroupSource s) => s.counted
        .where((w) => w.muscle == focus)
        .fold(0, (sum, w) => sum + w.sets);
    final from = [
      for (final s in loaded.from)
        if (focus == null || counted(s) > 0) s,
    ];
    if (focus != null) {
      from.sort((a, b) => counted(b).compareTo(counted(a)));
    }
    if (from.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
          child: Text(
            c.nothing,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
      ];
    }
    return [
      for (final s in from)
        FlatRow(
          label: exerciseName(s.exercise),
          subtitle: focus == null ? null : _setsDone(s.setsDone),
          trailing: Text.rich(
            t.figuresIn(
              focus != null ? setsText(counted(s)) : _setsDone(s.setsDone),
              TextStyle(
                fontSize: t.size.body,
                fontWeight: t.weight.bold,
                color: t.text,
              ),
            ),
          ),
          onTap: () => showLiftInfo(context, s.exercise),
        ),
    ];
  }

  static String _setsDone(int n) => n == 1
      ? copy.muscleGroups.fromSetsOne
      : copy.muscleGroups.fromSets.replaceAll('{n}', '$n');
}
