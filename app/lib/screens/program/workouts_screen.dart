/// The programme compiled: each workout as it will run now. A workout
/// opens to its lifts, each with what it is given (to why) and every
/// setting it runs with in a grid: the value that wins, never one under
/// it, and under each where it comes from, tapped to that setting.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../services/app_logger.dart';
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/busy.dart';
import '../../logic/exercises.dart';
import '../../logic/program_doc.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/compiled_workout.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/program_lines.dart';
import 'rule_fields.dart';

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
      AppLogger.instance.warn(
        'Programme',
        'workout not planned',
        error: e,
        fields: {'workout': id},
      );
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

/// One workout as it will run now ([CompiledWorkout]).
class WorkoutPlanScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final workout = doc.workout(workoutId);
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(workout?['name'] as String? ?? ''),
        actions: const [AiButton()],
      ),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [CompiledWorkout(workoutId: workoutId, plan: plan, doc: doc)],
      ),
    );
  }
}
