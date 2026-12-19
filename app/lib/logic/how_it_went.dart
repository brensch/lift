/// How a lift went, as the person says it once its last set is done, and
/// what that makes next time: the words the workout page, its bar and the
/// watch share.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/workout.pb.dart';
import 'weight_units.dart';

/// An answer's face: cake, OK hand, hot face; '' with no answer.
String answerFace(LiftAnswer answer) => switch (answer) {
  LiftAnswer.LIFT_ANSWER_EASY => copy.workout.quickEasy,
  LiftAnswer.LIFT_ANSWER_PERFECT => copy.workout.quickPerfect,
  LiftAnswer.LIFT_ANSWER_HARD => copy.workout.quickHard,
  _ => '',
};

/// "Next time: 160 lb × 5", or "Next time: 3×12" with no weight.
String nextTimeText(NextTime next, WeightUnit unit, Measure measure) {
  final suffix = switch (measure) {
    Measure.MEASURE_SECONDS => 's',
    Measure.MEASURE_METRES => 'm',
    _ => '',
  };
  final weight = formatWeight(next.weight, unit, includeUnit: true);
  final plan = next.weight > 0
      ? '$weight × ${next.reps}$suffix'
      : '${next.sets}×${next.reps}$suffix';
  return copy.workout.nextTime.replaceAll('{plan}', plan);
}
