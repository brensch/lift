/// A lift's guide: one rep of it, drawn and looped as an animated image
/// (`assets/guides/<key>/guide.webp`, and `guide_f.webp` with the women's
/// body), by the body chosen for the muscles page. Only lifts with one have
/// a guide ([hasLiftGuide]). When the phone asks for less motion it holds still on
/// its first frame.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../logic/exercises.dart';
import '../providers/settings_provider.dart';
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
  'dumbbell_romanian_deadlift',
  'ez_bar_curl',
  'reverse_lunge',
  'trap_bar_deadlift',
  'bodyweight_squat',
  'rope_pushdown',
  'stiff_leg_deadlift',
  'split_squat',
  'dumbbell_shrug',
  'push_press',
  'box_squat',
  'cable_lateral_raise',
  'incline_dumbbell_curl',
  'single_leg_romanian_deadlift',
};

/// The guides drawn with the women's body too; the rest show the men's
/// to everyone.
const _womensGuides = {
  'squat',
  'ez_bar_curl',
  'reverse_lunge',
  'trap_bar_deadlift',
  'dumbbell_romanian_deadlift',
  'bodyweight_squat',
  'rope_pushdown',
  'stiff_leg_deadlift',
  'split_squat',
  'dumbbell_shrug',
  'push_press',
  'box_squat',
  'cable_lateral_raise',
  'incline_dumbbell_curl',
  'single_leg_romanian_deadlift',
  'deadlift',
  'hammer_curl',
  'overhead_press',
  'bench_press',
  'barbell_row',
  'romanian_deadlift',
  'pull_up',
  'lat_pulldown',
};

bool hasLiftGuide(String exercise) => _guides.contains(exercise);

AssetImage _guide(String exercise, String? figure) {
  final womens = figure == 'f' && _womensGuides.contains(exercise);
  return AssetImage('assets/guides/$exercise/guide${womens ? '_f' : ''}.webp');
}

/// Reads [exercise]'s guide into the image cache, so the page that shows
/// it opens with it moving rather than popping it in a moment later.
/// Done before such a page opens, and for the lifts Home shows, while it
/// shows them; a lift without one is nothing to do.
Future<void> precacheLiftGuide(BuildContext context, String exercise) =>
    hasLiftGuide(exercise)
    ? precacheImage(
        _guide(exercise, context.read<SettingsProvider?>()?.bodyFigure),
        context,
      )
    : Future.value();

/// The drawings are black lines with orange muscles, on nothing. On a dark
/// page, the same in its colours: black drawn as its ink, white as its
/// ground, the drawings' orange as its orange.
Widget _inInk(ThemeSpec t, Widget drawing) {
  if (t.brightness == Brightness.light) return drawing;
  // The drawings' orange.
  const o = [0.86, 0.29, 0.125];
  final sum = o[0] + o[1] + o[2];
  final square = o[0] * o[0] + o[1] * o[1] + o[2] * o[2];
  // A channel of what is drawn, from the drawing's three: a mix of its
  // lightness (p) and its orangeness (q), solved to meet those colours.
  List<double> row(double ink, double ground, double orange) {
    final q =
        (3 * (orange - ink) - sum * (ground - ink)) / (3 * square - sum * sum);
    final p = (ground - ink - q * sum) / 3;
    return [for (final c in o) p + q * c, 0, ink * 255];
  }

  return ColorFiltered(
    colorFilter: ColorFilter.matrix([
      ...row(t.text.r, t.background.r, t.primary.r),
      ...row(t.text.g, t.background.g, t.primary.g),
      ...row(t.text.b, t.background.b, t.primary.b),
      0, 0, 0, 1, 0, //
    ]),
    child: drawing,
  );
}

class LiftGuide extends StatelessWidget {
  final String exercise;

  /// The square it sits in, for a small one in a list. Null is the full
  /// size one: as wide as it is given and always [height] tall, the same
  /// space for every lift, the drawing as large as fits in it.
  final double? size;

  static const height = 340.0;

  const LiftGuide({super.key, required this.exercise, this.size});

  @override
  Widget build(BuildContext context) {
    if (!hasLiftGuide(exercise)) return const SizedBox.shrink();
    final figure = context.select<SettingsProvider?, String?>(
      (s) => s?.bodyFigure,
    );
    // An animated image plays only while its ticker runs: held off, it
    // shows its first frame.
    return SizedBox(
      width: size ?? double.infinity,
      height: size ?? height,
      child: TickerMode(
        enabled: !MediaQuery.of(context).disableAnimations,
        child: _inInk(
          context.tokens,
          Image(
            image: _guide(exercise, figure),
            fit: BoxFit.contain,
            gaplessPlayback: true,
          ),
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
        child: SheetScroll(
          key: const Key('lift-info'),
          top: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              AppTheme.sheetHandle(context, gap: 0),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                child: PageTitle(exerciseName(exercise)),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: LiftInfoBody(exercise: exercise),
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
    final words = TextStyle(
      fontSize: t.size.bodyLg,
      height: 1.4,
      color: t.text,
    );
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
          LiftGuide(exercise: exercise),
        ],
        const SizedBox(height: 12),
        if (form.isEmpty)
          Text(copy.liftInfo.none, style: words.copyWith(color: t.muted))
        else
          LiftSteps(form, style: words),
      ],
    );
  }
}

/// Form cues, a step to a line, numbered when there is more than one.
class LiftSteps extends StatelessWidget {
  final String form;
  final TextStyle style;

  const LiftSteps(this.form, {super.key, required this.style});

  @override
  Widget build(BuildContext context) {
    final steps = [
      for (final line in form.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];
    if (steps.length < 2) return Text(form.trim(), style: style);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, step) in steps.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 28,
                  child: Text(
                    '${i + 1}.',
                    style: style.copyWith(
                      fontWeight: context.tokens.weight.bold,
                    ),
                  ),
                ),
                Expanded(child: Text(step, style: style)),
              ],
            ),
          ),
      ],
    );
  }
}
