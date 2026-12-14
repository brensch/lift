/// A workout compiled: as it will run now, each lift with what it's given
/// (to why it's that) and every setting it runs with in a grid, the value
/// that wins and under it where that comes from, tapped to that setting.
/// The workouts' pages and the next workout's page show it.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/plan_text.dart';
import '../logic/program_doc.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../screens/next_lift_screen.dart';
import '../screens/program/settings_screen.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'phase_strip.dart' show phaseLine;

class CompiledWorkout extends StatefulWidget {
  /// The programme's workout this is.
  final String workoutId;

  /// It planned now.
  final TemplatePlan plan;

  /// The programme it was planned from.
  final ProgramDoc doc;

  const CompiledWorkout({
    super.key,
    required this.workoutId,
    required this.plan,
    required this.doc,
  });

  @override
  State<CompiledWorkout> createState() => _CompiledWorkoutState();
}

class _CompiledWorkoutState extends State<CompiledWorkout> {
  late TemplatePlan _plan = widget.plan;
  late ProgramDoc _doc = widget.doc;

  /// A setting's page, then the workout planned again: it may have moved.
  Future<void> _openSettings(SettingsLevel level) async {
    final wp = context.read<WorkoutProvider>();
    await showSettings(context, level);
    final doc = ProgramDoc(await wp.programDocument());
    final workout = doc.workout(widget.workoutId);
    if (workout == null) return;
    final plan = await wp.planTemplate(
      (workout['exercises'] as List).cast<String>(),
      templateId: widget.workoutId,
    );
    if (mounted) {
      setState(() {
        _doc = doc;
        _plan = plan;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final status = context.watch<WorkoutProvider>().phase;
    final phase = status == null || status.detour || status.phaseId.isEmpty
        ? null
        : status.phaseId;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin,
            12,
            FlatSection.margin,
            4,
          ),
          child: Row(
            children: [
              if (status != null) PhaseChip(phaseLine(status)),
              const Spacer(),
              Text(
                copy.workouts.minutes.replaceAll(
                  '{n}',
                  '${planMinutes(_plan.estimatedSeconds)}',
                ),
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Divider(height: 1, color: t.hairline),
        for (final p in _plan.plans)
          _LiftPlan(
            plan: p,
            doc: _doc,
            workout: widget.workoutId,
            phase: phase,
            unit: unit,
            onSource: _openSettings,
          ),
      ],
    );
  }
}

/// The phase running, in a chip: "● Strength · week 1 of 3".
class PhaseChip extends StatelessWidget {
  final String text;

  const PhaseChip(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: t.primary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(t.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: t.primary, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              fontSize: t.size.small,
              fontWeight: t.weight.bold,
              color: t.primary,
            ),
          ),
        ],
      ),
    );
  }
}

/// One setting of a lift as it runs: its name, the value, and the level
/// it comes from.
typedef _Field = ({String name, String value, SettingsLevel from});

/// One lift of the workout: its name and load (to why it's that), then
/// its settings on a line, each in the colour of where it comes from, and
/// under them a key of those places, each tapped to its setting.
class _LiftPlan extends StatelessWidget {
  final ExercisePlan plan;
  final ProgramDoc doc;
  final String workout;
  final String? phase;
  final WeightUnit unit;
  final ValueChanged<SettingsLevel> onSource;

  const _LiftPlan({
    required this.plan,
    required this.doc,
    required this.workout,
    required this.phase,
    required this.unit,
    required this.onSource,
  });

  List<_Field> _fields() {
    final r = copy.rules;
    final d = plan.decision;
    final lift = d.exercise;
    final levels = [
      SettingsLevel.inWorkout(workout, lift),
      if (phase != null) ...[
        SettingsLevel.phase(phase!, lift: lift),
        SettingsLevel.phase(phase!),
      ],
      SettingsLevel.lift(lift),
      const SettingsLevel.defaults(),
    ];
    SettingsLevel from(String field) => doc.from(field, levels).$2;
    final resolved = doc.resolved(lift, workout: workout, phase: phase);
    final rest = d.restSeconds;
    return [
      (name: r.lineSets, value: '${d.sets}', from: from('sets')),
      (name: r.lineReps, value: repsText(resolved['reps']), from: from('reps')),
      (
        name: r.lineRest,
        value: '${rest ~/ 60}:${(rest % 60).toString().padLeft(2, '0')}',
        from: from('rest_seconds'),
      ),
      (
        name: r.lineWarmups,
        value: d.warmups ? r.on : r.off,
        from: from('warmups'),
      ),
      (
        name: r.lineProgression,
        value: ruleShort(resolved['progression'] as Json, unit),
        from: from('progression'),
      ),
      (
        name: r.lineScheme,
        value: schemeLabel(d.scheme, lift: lift),
        from: from('scheme'),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final d = plan.decision;
    final fields = _fields();
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        12,
        FlatSection.margin,
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The lift and its load, to why it's that.
          InkWell(
            onTap: () => openNextLift(context, plan),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    exerciseName(d.exercise),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.bodyLg,
                      fontWeight: t.weight.heavy,
                      color: t.text,
                    ),
                  ),
                ),
                Text(
                  planLine(d, unit),
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          ..._line(context, fields),
        ],
      ),
    );
  }

  /// The settings grouped by where they come from, side by side: each
  /// group its values, a line under them, and under that the place, the
  /// whole tapped to that setting. A line in the text's colour where the
  /// phase or this workout sets them (what's different now), quiet where
  /// it is the usual.
  List<Widget> _line(BuildContext context, List<_Field> fields) {
    final t = context.tokens;
    final r = copy.rules;
    final w = copy.workouts;
    final groups = <SettingsLevel, Map<String, String>>{};
    // Most particular first: this workout, the phase, the lift, every lift.
    int rank(SettingsLevel l) => switch (l) {
      _ when l.workout != null => 0,
      _ when l.phase != null && l.lift != null => 1,
      _ when l.phase != null => 2,
      _ when l.isDefaults => 4,
      _ => 3,
    };
    for (final f in [
      ...fields,
    ]..sort((a, b) => rank(a.from).compareTo(rank(b.from)))) {
      groups.putIfAbsent(f.from, () => {})[f.name] = f.value;
    }
    // A group's values in words: "5×5 · 3:00 rest", "Linear".
    String words(Map<String, String> v) => [
      if (v.containsKey(r.lineSets) && v.containsKey(r.lineReps))
        '${v[r.lineSets]}×${v[r.lineReps]}'
      else ...[
        if (v[r.lineSets] case final n?) w.sets.replaceAll('{n}', n),
        if (v[r.lineReps] case final n?) w.reps.replaceAll('{n}', n),
      ],
      if (v[r.lineRest] case final rest?) w.rest.replaceAll('{rest}', rest),
      ?v[r.lineProgression],
      ?v[r.lineScheme],
      if (v[r.lineWarmups] case final on?)
        on == r.on ? w.warmupsOn : w.warmupsOff,
    ].join(' · ');
    return [
      Wrap(
        spacing: 14,
        runSpacing: 8,
        children: [
          for (final MapEntry(key: level, value: v) in groups.entries)
            InkWell(
              onTap: () => onSource(level),
              child: IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      words(v),
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Container(
                      height: 2,
                      color: level.workout != null || level.phase != null
                          ? t.text
                          : t.hairline,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _sourceName(level),
                      style: TextStyle(
                        fontSize: t.size.caption,
                        color: t.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ];
  }

  /// Where a setting comes from, in a word or two: "this workout",
  /// "Strength", "Strength, every lift", "squat", "every lift".
  String _sourceName(SettingsLevel level) {
    final r = copy.rules;
    if (level.isDefaults) return r.levelDefaults;
    if (level.workout != null) return copy.workouts.thisWorkout;
    if (level.phase != null) {
      final name = doc.phase(level.phase!)?['name'] as String? ?? '';
      return level.lift == null
          ? r.levelPhaseEveryLift.replaceAll('{phase}', name)
          : name;
    }
    return exerciseName(plan.decision.exercise).toLowerCase();
  }
}
