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
};

bool hasLiftGuide(String exercise) => _guides.contains(exercise);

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
        child: Image.asset(
          'assets/guides/$exercise/guide.webp',
          fit: BoxFit.contain,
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
Future<void> showLiftInfo(BuildContext context, String exercise) =>
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      routeSettings: const RouteSettings(name: 'lift-info'),
      builder: (_) => LiftInfoSheet(exercise: exercise),
    );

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
                child: _InfoBody(exercise: exercise),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The guide, then the form cues.
class _InfoBody extends StatelessWidget {
  final String exercise;

  const _InfoBody({required this.exercise});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final form = liftForm(exercise);
    final shares =
        ExerciseCatalog.of(exercise)?.weights ?? const <MuscleShare>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
        // What one working set counts for each muscle it trains, as pills.
        if (shares.isNotEmpty) ...[
          const SizedBox(height: 20),
          SectionLabel(copy.exerciseEditor.countsHeading),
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
      ],
    );
  }
}
