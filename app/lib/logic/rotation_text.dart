/// The words for the rotation: Home's line under the suggested workout,
/// from the core's structured reason, the rotation check's warnings, and
/// what a workout would add to the rotation.
library;

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import 'exercises.dart';
import 'muscles.dart' show Muscles, percentText;

/// At most this many muscles on each side of the reason line.
const _shown = 2;

String _muscle(String key) => muscleShort(key);

/// "a", "a and b", "a, b and c".
String joinList(List<String> items) {
  if (items.length <= 1) return items.join();
  final head = items.sublist(0, items.length - 1).join(', ');
  return '$head ${copy.rotation.and} ${items.last}';
}

String _sets(double sets) =>
    sets % 1 == 0 ? sets.toStringAsFixed(0) : sets.toStringAsFixed(1);

/// How far along [m] is: "2/10"; a group of small muscles, whose sets are
/// how full it is of its target, "20%".
String standingOf(SuggestionMuscle m) => MuscleCatalog.small && m.target > 0
    ? percentText(m.sets7d / m.target)
    : '${_sets(m.sets7d)}/${m.target}';

/// What is still recovering: the small muscle, where they count, since the
/// rest of its group may be ready; else the group.
String waitingName(RecoveringMuscle m) =>
    m.muscle.isEmpty ? _muscle(m.key) : Muscles.name(m.muscle);

/// Each muscle [reason] waits for, once: one in two groups comes with both.
List<RecoveringMuscle> waitingOf(SuggestionReason reason) {
  final seen = <String>{};
  return [
    for (final m in reason.recovering)
      if (seen.add(m.muscle.isEmpty ? m.key : m.muscle)) m,
  ];
}

String _sentence(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// "Chest 2/10 and back 0/10 this week, both rested · quads recovering
/// (20h)". When every workout opens on a muscle still recovering, that
/// and nothing else. Empty when there is no reason to give.
String suggestionLine(SuggestionReason reason) {
  final r = copy.rotation;
  switch (reason.rule) {
    case NextRule.NEXT_RULE_SEQUENCE:
      return r.inOrder;
    case NextRule.NEXT_RULE_SCHEDULE:
      return switch (reason.daysUntil) {
        0 => r.scheduledToday,
        1 => r.scheduledTomorrow,
        final days => r.scheduledIn.replaceAll('{days}', '$days'),
      };
    default:
      break;
  }
  if (reason.hasFirstLiftRecovering()) {
    final waiting = reason.firstLiftRecovering;
    return r.firstLift
        .replaceAll('{muscle}', waitingName(waiting))
        .replaceAll('{hours}', '${waiting.hoursRemaining}');
  }
  final parts = <String>[];
  if (reason.fallback) {
    parts.add(r.fallback);
  } else {
    final behind = reason.behind.take(_shown).toList();
    if (behind.isNotEmpty) {
      final muscles = joinList([
        for (final m in behind)
          '${_muscle(m.key).toLowerCase()} ${standingOf(m)}',
      ]);
      final waiting = {for (final m in reason.recovering) m.key};
      final small = MuscleCatalog.small;
      final template = behind.any((m) => waiting.contains(m.key))
          ? (small ? r.behindDays : r.behind)
          : behind.length == 1
          ? (small ? r.restedOneDays : r.restedOne)
          : (small ? r.restedTwoDays : r.restedTwo);
      parts.add(template.replaceAll('{muscles}', muscles));
    }
  }
  final recovering = waitingOf(reason)
      .take(_shown)
      .map(
        (m) => r.recovering
            .replaceAll('{muscle}', waitingName(m).toLowerCase())
            .replaceAll('{hours}', '${m.hoursRemaining}'),
      );
  parts.addAll(recovering);
  return _sentence(parts.join(' · '));
}

/// One plain line per warning, in the order the core gives them (the gap
/// is not said: each workout's addition says it instead); [names] maps a
/// template id to its name.
List<String> rotationWarningLines(
  RotationCheck check,
  Map<String, String> names,
) {
  final r = copy.rotation;
  String name(String id) => names[id] ?? '?';
  return [
    for (final w in check.warnings)
      switch (w.kind) {
        RotationWarningKind.ROTATION_WARNING_KIND_OVERLAP =>
          r.overlap
              .replaceAll('{a}', name(w.templateIds.first))
              .replaceAll('{b}', name(w.templateIds.last))
              .replaceAll('{shared}', '${w.shared}')
              .replaceAll('{of}', '${w.of}'),
        _ => '',
      },
  ].where((line) => line.isNotEmpty).toList();
}

/// "Trains calves and core, which you don't have.": what a workout would
/// add to the rotation. Empty when it adds nothing.
String additionLine(List<String> muscles) => muscles.isEmpty
    ? ''
    : copy.rotation.adds.replaceAll(
        '{muscles}',
        joinList([for (final m in muscles) _muscle(m).toLowerCase()]),
      );

/// What each workout would add, from the check: the user's templates by
/// id, and library entries by library id.
({Map<String, List<String>> templates, Map<String, List<String>> library})
additionsOf(RotationCheck? check) => (
  templates: {
    for (final a in check?.additions ?? const <RotationAddition>[])
      if (a.templateId.isNotEmpty) a.templateId: a.muscleKeys,
  },
  library: {
    for (final a in check?.additions ?? const <RotationAddition>[])
      if (a.libraryId.isNotEmpty) a.libraryId: a.muscleKeys,
  },
);
