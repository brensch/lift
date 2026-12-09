/// A lift's guide: one rep of it, drawn and looped as an animated image
/// (`assets/guides/<key>/guide.webp`). Only lifts with one have a guide
/// ([hasLiftGuide]). When the phone asks for less motion it holds still on
/// its first frame.
library;

import 'package:material_ui/material_ui.dart';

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
  'pull_up',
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
