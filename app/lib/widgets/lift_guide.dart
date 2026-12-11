/// A lift's guide: one rep of it, drawn and looped as an animated image
/// (`assets/guides/<key>/guide.webp`). Only lifts with one have a guide
/// ([hasLiftGuide]). When the phone asks for less motion it holds still on
/// its first frame.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/exercises.dart';
import '../theme/app_theme.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// The lifts with a guide, by key.
const _guides = {
  'squat',
  'bench_press',
  'barbell_row',
  'romanian_deadlift',
  'overhead_press',
  'lat_pulldown',
  'incline_dumbbell_press',
  'deadlift',
  'bulgarian_split_squat',
  'calf_raise',
  'dumbbell_bench_press',
  'dumbbell_shoulder_press',
  'lateral_raise',
  'face_pull',
  'dumbbell_row',
  'seated_cable_row',
  'barbell_curl',
  'hammer_curl',
  'tricep_pushdown',
  'skull_crusher',
  'chin_up',
  'lunge',
  'hip_thrust',
  'front_squat',
  'leg_curl',
  'leg_extension',
  'leg_press',
  'incline_bench_press',
  'arnold_press',
  'cable_fly',
  'chest_dip',
  'close_grip_bench_press',
  'dumbbell_curl',
  'dumbbell_fly',
  'front_raise',
  'glute_bridge',
  'goblet_squat',
  'good_morning',
  'machine_chest_press',
  'overhead_tricep_extension',
  'pendlay_row',
  'preacher_curl',
  'pull_up',
  'push_up',
  'sumo_deadlift',
  'ab_wheel_rollout',
  'back_extension',
  'cable_crunch',
  'cable_curl',
  'cable_pull_through',
  'concentration_curl',
  'crunch',
  'curtsy_lunge',
  'frog_pump',
  'glute_kickback',
  'hack_squat',
  'hanging_leg_raise',
  'hip_abduction',
  'hip_adduction',
  'mountain_climber',
  'nordic_curl',
  'pec_deck',
  'plank',
  'rear_delt_fly',
  'russian_twist',
  'seated_calf_raise',
  'shrug',
  'single_leg_hip_thrust',
  'sit_up',
  'step_up',
  'sumo_squat',
  't_bar_row',
  'tricep_dip',
  'upright_row',
  'walking_lunge',
  'tricep_kickback',
};

bool hasLiftGuide(String exercise) => _guides.contains(exercise);

AssetImage _guide(String exercise) =>
    AssetImage('assets/guides/$exercise/guide.webp');

/// Reads [exercise]'s guide into the image cache, so the page that shows
/// it opens with it moving rather than popping it in a moment later.
/// Done before such a page opens, and for the lifts Home shows, while it
/// shows them; a lift without one is nothing to do.
Future<void> precacheLiftGuide(BuildContext context, String exercise) =>
    hasLiftGuide(exercise)
    ? precacheImage(_guide(exercise), context)
    : Future.value();

class LiftGuide extends StatelessWidget {
  final String exercise;
  final double size;

  const LiftGuide({super.key, required this.exercise, this.size = 112});

  @override
  Widget build(BuildContext context) {
    if (!hasLiftGuide(exercise)) return const SizedBox.shrink();
    // An animated image plays only while its ticker runs: held off, it
    // shows its first frame.
    return SizedBox.square(
      dimension: size,
      child: TickerMode(
        enabled: !MediaQuery.of(context).disableAnimations,
        child: Image(
          image: _guide(exercise),
          fit: BoxFit.contain,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}

/// How to do [exercise] well: its own form cues, else its description.
String liftForm(String exercise) {
  final lift = ExerciseCatalog.of(exercise);
  if (lift == null) return '';
  return lift.form.isNotEmpty ? lift.form : lift.description;
}

/// Whether [exercise] has anything for its info sheet: a guide or words.
bool hasLiftInfo(String exercise) =>
    hasLiftGuide(exercise) ||
    liftForm(exercise).isNotEmpty ||
    (ExerciseCatalog.of(exercise)?.weights.isNotEmpty ?? false);

/// The lift's info sheet: its guide moving through a rep, and its form
/// cues under it. The same from a workout and from the lift's page.
Future<void> showLiftInfo(BuildContext context, String exercise) async {
  await precacheLiftGuide(context, exercise);
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    routeSettings: const RouteSettings(name: 'lift-info'),
    builder: (_) => LiftInfoSheet(exercise: exercise),
  );
}

class LiftInfoSheet extends StatelessWidget {
  final String exercise;

  const LiftInfoSheet({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) {
    // Headed as the lift's edit sheet is: the handle, then its name.
    return Container(
      color: AppTheme.sheetColor(context),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            key: const Key('lift-info'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTheme.sheetHandle(context, gap: 0),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: PageTitle(exerciseName(exercise)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: LiftInfoBody(exercise: exercise),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The guide, then the form cues.
class LiftInfoBody extends StatelessWidget {
  final String exercise;

  const LiftInfoBody({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final form = liftForm(exercise);
    final shares =
        ExerciseCatalog.of(exercise)?.weights ?? const <MuscleShare>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // What one working set counts for each muscle it trains, as pills,
        // under the lift's name.
        if (shares.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final w in shares)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: t.brSm,
                    border: Border.all(color: t.hairline),
                  ),
                  child: Text.rich(
                    TextSpan(
                      text: muscleName(w.muscle),
                      children: [
                        TextSpan(
                          text: '  ${shareText(w.sets)}',
                          style: TextStyle(color: t.muted),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (hasLiftGuide(exercise)) ...[
          const SizedBox(height: 12),
          Center(child: LiftGuide(exercise: exercise, size: 220)),
        ],
        const SizedBox(height: 12),
        Text(
          form.isEmpty ? copy.liftInfo.none : form,
          style: TextStyle(
            fontSize: t.size.bodyLg,
            height: 1.4,
            color: form.isEmpty ? t.muted : t.text,
          ),
        ),
      ],
    );
  }
}
