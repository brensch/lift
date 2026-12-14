/// The programme compiled: each workout as it will run now. A workout
/// opens to its lifts, each with what it is given (to why) and every
/// setting it runs with in a grid: the value that wins, never one under
/// it, and under each where it comes from, tapped to that setting.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/busy.dart';
import '../../logic/exercises.dart';
import '../../logic/plan_text.dart';
import '../../logic/program_doc.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/phase_strip.dart' show phaseLine;
import '../../widgets/program_lines.dart';
import '../next_lift_screen.dart';
import 'rule_fields.dart';
import 'settings_screen.dart';

class WorkoutsScreen extends StatefulWidget {
  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const WorkoutsScreen({super.key, this.loaded});

  @override
  State<WorkoutsScreen> createState() => _WorkoutsScreenState();
}

class _WorkoutsScreenState extends State<WorkoutsScreen> {
  ProgramDoc? _doc;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _doc = ProgramDoc(loaded);
    }
  }

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _doc = ProgramDoc(doc));
  }

  /// [workout] planned first, then its page.
  Future<void> _open(Json workout) async {
    final wp = context.read<WorkoutProvider>();
    final id = workout['id'] as String;
    TemplatePlan? plan;
    try {
      plan = await Busy.during(
        wp.planTemplate(
          (workout['exercises'] as List).cast<String>(),
          templateId: id,
        ),
      );
    } catch (e) {
      debugPrint('Planning $id failed: $e');
    }
    if (!mounted || plan == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ChangeNotifierProvider.value(
          value: wp,
          child: WorkoutPlanScreen(workoutId: id, plan: plan!, doc: _doc!),
        ),
      ),
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final w = copy.workouts;
    final doc = _doc;
    final workouts = [
      ...?doc?.workouts.where((w) => w['rotation'] != false),
      ...?doc?.workouts.where((w) => w['rotation'] == false),
    ];
    return Scaffold(
      appBar: AppBar(title: PageTitle(w.title), actions: const [AiButton()]),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final workout in workouts)
                  ProgramLine(
                    label: workout['name'] as String,
                    labelWidth: 150,
                    strongLabel: true,
                    value: [
                      for (final key in workout['exercises'] as List)
                        exerciseName(key as String),
                    ].join(', '),
                    quiet: true,
                    detail: workout['rotation'] == false
                        ? w.notInRotation
                        : null,
                    onTap: () => _open(workout),
                  ),
              ],
            ),
    );
  }
}

/// One workout as it will run now: each lift's load (to why), then its
/// settings in a grid, each with where it comes from (to that setting).
class WorkoutPlanScreen extends StatefulWidget {
  final String workoutId;
  final TemplatePlan plan;
  final ProgramDoc doc;

  const WorkoutPlanScreen({
    super.key,
    required this.workoutId,
    required this.plan,
    required this.doc,
  });

  @override
  State<WorkoutPlanScreen> createState() => _WorkoutPlanScreenState();
}

class _WorkoutPlanScreenState extends State<WorkoutPlanScreen> {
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
    final w = copy.workouts;
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final status = context.watch<WorkoutProvider>().phase;
    final phase = status == null || status.detour || status.phaseId.isEmpty
        ? null
        : status.phaseId;
    final workout = _doc.workout(widget.workoutId);
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(workout?['name'] as String? ?? ''),
        actions: const [AiButton()],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          FlatSection(
            child: Text(
              [
                w.minutes.replaceAll(
                  '{n}',
                  '${planMinutes(_plan.estimatedSeconds)}',
                ),
                if (status != null) phaseLine(status),
              ].join(' · '),
              style: TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: t.muted,
              ),
            ),
          ),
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
      ),
    );
  }
}

/// One lift of the workout: its name and load (to why it's that), then a
/// grid of its settings, each the value it runs with and under it where
/// that comes from.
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

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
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
    // Where [field] comes from: the first level that sets it.
    SettingsLevel from(String field) => doc.from(field, levels).$2;
    final resolved = doc.resolved(lift, workout: workout, phase: phase);
    final w = copy.workouts;
    final rest = d.restSeconds;
    Widget cell(String value, String field) => _Cell(
      value: value,
      from: _sourceName(doc, from(field), lift),
      onTap: () => onSource(from(field)),
    );
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        10,
        FlatSection.margin,
        8,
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
                    exerciseName(lift),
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
          const SizedBox(height: 4),
          Row(
            children: [
              cell(w.sets.replaceAll('{n}', '${d.sets}'), 'sets'),
              cell(
                w.reps.replaceAll('{n}', repsText(resolved['reps'])),
                'reps',
              ),
              cell(
                w.rest.replaceAll(
                  '{rest}',
                  '${rest ~/ 60}:${(rest % 60).toString().padLeft(2, '0')}',
                ),
                'rest_seconds',
              ),
            ],
          ),
          Row(
            children: [
              cell(d.warmups ? w.warmupsOn : w.warmupsOff, 'warmups'),
              cell(
                ruleShort(resolved['progression'] as Json, unit),
                'progression',
              ),
              cell(schemeLabel(d.scheme, lift: lift), 'scheme'),
            ],
          ),
        ],
      ),
    );
  }

  /// Where a setting comes from, in a word or two: "this workout",
  /// "Strength", "Strength, every lift", "squat", "every lift".
  static String _sourceName(ProgramDoc doc, SettingsLevel level, String lift) {
    final r = copy.rules;
    if (level.isDefaults) return r.levelDefaults;
    if (level.workout != null) return copy.workouts.thisWorkout;
    if (level.phase != null) {
      final name = doc.phase(level.phase!)?['name'] as String? ?? '';
      return level.lift == null
          ? r.levelPhaseEveryLift.replaceAll('{phase}', name)
          : name;
    }
    return exerciseName(lift).toLowerCase();
  }
}

/// A setting in the grid: the value it runs with and where that comes
/// from, the whole tapped to that setting.
class _Cell extends StatelessWidget {
  final String value;
  final String from;
  final VoidCallback onTap;

  const _Cell({required this.value, required this.from, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(t.radiusXs),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: t.size.body,
                  fontWeight: t.weight.bold,
                  color: t.text,
                ),
              ),
              Text(
                from,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: t.size.caption, color: t.primary),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
