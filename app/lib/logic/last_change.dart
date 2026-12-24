/// The last change to a workout in words: "Squat sets and reps", "Bench Press
/// for Overhead Press", "Leg Curl removed".
library;

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import 'exercises.dart';

String lastChangeWords(LastChange change) {
  final c = copy.liveEdit;
  final template = switch (change.kind) {
    LastChangeKind.LAST_CHANGE_KIND_ADDED => c.added,
    LastChangeKind.LAST_CHANGE_KIND_REMOVED => c.removed,
    LastChangeKind.LAST_CHANGE_KIND_SWAPPED => c.swapped,
    LastChangeKind.LAST_CHANGE_KIND_ORDER => c.order,
    LastChangeKind.LAST_CHANGE_KIND_GROUPED => c.superset,
    LastChangeKind.LAST_CHANGE_KIND_UNGROUPED => c.noSuperset,
    LastChangeKind.LAST_CHANGE_KIND_WARMUPS_SKIPPED => c.warmupsSkipped,
    LastChangeKind.LAST_CHANGE_KIND_ACCEPTED => c.accepted,
    _ => change.fields.isEmpty ? c.changed : c.sets,
  };
  return template
      .replaceAll('{exercise}', exerciseName(change.exercise))
      .replaceAll('{to}', exerciseName(change.exercise))
      .replaceAll('{from}', exerciseName(change.insteadOf))
      .replaceAll(
        '{what}',
        _listed([
          for (final field in change.fields)
            switch (field) {
              'weight' => c.whatWeight,
              'sets' => c.whatSets,
              'reps' => c.whatReps,
              'rest_seconds' => c.whatRest,
              'every_seconds' => c.whatEvery,
              'rep_ms' => c.whatPace,
              _ => c.whatAmrap,
            },
        ]),
      );
}

/// "sets, reps and rest".
String _listed(List<String> what) => what.length < 2
    ? what.join()
    : copy.liveEdit.whatAnd
          .replaceAll('{some}', what.sublist(0, what.length - 1).join(', '))
          .replaceAll('{last}', what.last);
