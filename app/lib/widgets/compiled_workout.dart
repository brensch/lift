/// A workout compiled: as it will run now, each lift with what it's given
/// (to why it's that) and every setting it runs with, the value that wins,
/// each tapped to where it comes from and on to that setting.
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
import '../theme/app_theme.dart';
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
            lift: _Lift(p, _doc, widget.workoutId, phase, unit),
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

/// A lift of the workout as it will run: its plan, and each setting with
/// where it comes from.
class _Lift {
  final ExercisePlan plan;
  final ProgramDoc doc;
  final WeightUnit unit;
  late final _Field sets, reps, rest, warmups, progression, scheme;

  _Lift(this.plan, this.doc, String workout, String? phase, this.unit) {
    final r = copy.rules;
    final d = plan.decision;
    final lift = d.exercise;
    final levels = [
      SettingsLevel.inWorkout(workout, lift),
      if (phase != null) ...[
        SettingsLevel.phase(phase, lift: lift),
        SettingsLevel.phase(phase),
      ],
      SettingsLevel.lift(lift),
      const SettingsLevel.defaults(),
    ];
    SettingsLevel from(String field) => doc.from(field, levels).$2;
    final resolved = doc.resolved(lift, workout: workout, phase: phase);
    final seconds = d.restSeconds;
    sets = (name: r.lineSets, value: '${d.sets}', from: from('sets'));
    reps = (
      name: r.lineReps,
      value: repsText(resolved['reps']),
      from: from('reps'),
    );
    rest = (
      name: r.lineRest,
      value: '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}',
      from: from('rest_seconds'),
    );
    warmups = (
      name: r.lineWarmups,
      value: d.warmups ? r.on : r.off,
      from: from('warmups'),
    );
    progression = (
      name: r.lineProgression,
      value: ruleShort(resolved['progression'] as Json, unit),
      from: from('progression'),
    );
    scheme = (
      name: r.lineScheme,
      value: schemeLabel(d.scheme, lift: lift),
      from: from('scheme'),
    );
  }

  String get name => exerciseName(plan.decision.exercise);
  String get load => planLine(plan.decision, unit);
  bool get warm => plan.decision.warmups;
  List<_Field> get fields => [sets, reps, rest, warmups, progression, scheme];

  /// Where a setting comes from ([levelName]).
  String source(SettingsLevel level) => levelName(doc, level);
}

/// Set by the phase or this workout: what's different now.
bool _changed(SettingsLevel level) =>
    level.workout != null || level.phase != null;

/// Where [f] comes from, in a sheet, with the way there.
Future<void> _explain(
  BuildContext context,
  _Lift lift,
  _Field f,
  ValueChanged<SettingsLevel> onSource,
) async {
  final t = context.tokens;
  final w = copy.workouts;
  final go = await showModalBottomSheet<bool>(
    context: context,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          0,
          FlatSection.margin,
          FlatSection.margin,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppTheme.sheetHandle(sheet, inset: FlatSection.margin),
            Text(
              '${lift.name} · ${f.name}',
              style: TextStyle(fontSize: t.size.small, color: t.muted),
            ),
            const SizedBox(height: 4),
            Text(
              f.value,
              style: TextStyle(
                fontSize: t.size.headline,
                fontWeight: t.weight.heavy,
                color: t.text,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              w.from.replaceAll('{source}', lift.source(f.from)),
              style: TextStyle(fontSize: t.size.body, color: t.text),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(sheet, true),
              child: Text(w.change),
            ),
          ],
        ),
      ),
    ),
  );
  if (go == true) onSource(f.from);
}

/// A value, tapped to where it comes from; a dot after it when the phase
/// or this workout sets it.
class _Value extends StatelessWidget {
  final _Lift lift;
  final _Field field;
  final ValueChanged<SettingsLevel> onSource;
  final String? text;
  final TextStyle? style;

  const _Value(this.lift, this.field, this.onSource, {this.text, this.style});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: () => _explain(context, lift, field, onSource),
      borderRadius: BorderRadius.circular(t.radiusXs),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Flexible(
            child: Text(
              text ?? field.value,
              style:
                  style ??
                  TextStyle(
                    fontSize: t.size.body,
                    fontWeight: t.weight.bold,
                    color: t.text,
                  ),
            ),
          ),
          if (_changed(field.from))
            Padding(
              padding: const EdgeInsets.only(left: 2, top: 2),
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(
                  color: t.primary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The lift's name and what it's given, tapped to why.
class _Head extends StatelessWidget {
  final _Lift lift;

  const _Head(this.lift);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: () => openNextLift(context, lift.plan),
      child: Row(
        children: [
          Expanded(
            child: Text(
              lift.name,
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
            lift.load,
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
    );
  }
}

/// One lift of the workout: its name and load (to why it's that), then
/// its settings as a sentence, each value tapped to where it comes from.
class _LiftPlan extends StatelessWidget {
  final _Lift lift;
  final ValueChanged<SettingsLevel> onSource;

  const _LiftPlan({required this.lift, required this.onSource});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        12,
        FlatSection.margin,
        12,
      ),
      child: _prose(context),
    );
  }

  /// A sentence, its values the links.
  Widget _prose(BuildContext context) {
    final t = context.tokens;
    final w = copy.workouts;
    final body = TextStyle(fontSize: t.size.body, color: t.muted, height: 1.5);
    final strong = TextStyle(
      fontSize: t.size.body,
      fontWeight: t.weight.bold,
      color: t.text,
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.dotted,
      decorationColor: t.muted,
    );
    final values = <String, (_Field, String)>{
      'sets': (lift.sets, lift.sets.value),
      'reps': (lift.reps, lift.reps.value),
      'rest': (lift.rest, lift.rest.value),
      'warmups': (lift.warmups, lift.warm ? w.proseWarm : w.proseCold),
      'progression': (lift.progression, lift.progression.value.toLowerCase()),
      'scheme': (lift.scheme, lift.scheme.value.toLowerCase()),
    };
    final spans = <InlineSpan>[];
    // One set rests between nothing.
    final template = lift.sets.value == '1' ? w.proseOne : w.prose;
    var at = 0;
    for (final m in RegExp(r'\{(\w+)\}').allMatches(template)) {
      spans.add(TextSpan(text: template.substring(at, m.start)));
      final (field, text) = values[m.group(1)]!;
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.baseline,
          baseline: TextBaseline.alphabetic,
          child: _Value(lift, field, onSource, text: text, style: strong),
        ),
      );
      at = m.end;
    }
    spans.add(TextSpan(text: template.substring(at)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Head(lift),
        const SizedBox(height: 4),
        Text.rich(TextSpan(children: spans), style: body),
      ],
    );
  }
}
