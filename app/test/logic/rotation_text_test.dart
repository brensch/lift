import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/copy.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/logic/muscles.dart';
import 'package:schlift/logic/rotation_text.dart';

SuggestionMuscle behind(String muscle, double sets) =>
    SuggestionMuscle(key: muscle, sets7d: sets, target: 10);

RecoveringMuscle recovering(String muscle, int hours) =>
    RecoveringMuscle(key: muscle, hoursRemaining: hours);

void main() {
  final r = copy.rotation;

  group('suggestionLine', () {
    test('a group of small muscles is how full it is', () {
      MuscleCatalog.set(const [], small: true);
      addTearDown(() => MuscleCatalog.set(const []));
      final line = suggestionLine(
        SuggestionReason(
          behind: [SuggestionMuscle(key: 'chest', sets7d: 6.6, target: 10)],
        ),
      );
      expect(line, contains('66%'));
      expect(line, isNot(contains('/10')));
    });

    test('a group part rested, part recovering, names the part, once', () {
      Muscles.set(
        ListMusclesResponse(
          muscles: [Muscle(id: 'deltoid_lateral', name: 'Side delt')],
        ),
      );
      addTearDown(() => Muscles.set(ListMusclesResponse()));
      RecoveringMuscle waiting(String group) => RecoveringMuscle(
        key: group,
        muscle: 'deltoid_lateral',
        hoursRemaining: 2,
      );
      final reason = SuggestionReason(
        behind: [behind('side_delts', 6), behind('chest', 8)],
        recovering: [waiting('side_delts'), waiting('push')],
      );
      final line = suggestionLine(reason);
      expect(line, isNot(contains('rested')));
      expect('side delt recovering'.allMatches(line), hasLength(1));
      expect(waitingOf(reason), hasLength(1));
    });

    test('two rested muscles, then what is recovering', () {
      final line = suggestionLine(
        SuggestionReason(
          behind: [
            behind('chest', 2),
            behind('back', 0),
            behind('biceps', 1.5),
          ],
          recovering: [recovering('quads', 20)],
        ),
      );
      final muscles = 'chest 2/10 ${r.and} back 0/10';
      final rested = r.restedTwo.replaceAll('{muscles}', muscles);
      final out = r.recovering
          .replaceAll('{muscle}', 'quads')
          .replaceAll('{hours}', '20');
      final expected = '$rested · $out';
      expect(line, expected[0].toUpperCase() + expected.substring(1));
    });

    test('one muscle, half sets shown to one place', () {
      final line = suggestionLine(
        SuggestionReason(behind: [behind('core', 4.5)]),
      );
      expect(line, contains('4.5/10'));
      expect(line, startsWith('C'));
    });

    test('every first lift recovering, and the fallback, say so', () {
      final waiting = suggestionLine(
        SuggestionReason(
          firstLiftRecovering: recovering('chest', 5),
          behind: [behind('back', 8)],
        ),
      );
      expect(
        waiting,
        r.firstLift.replaceAll('{muscle}', 'Chest').replaceAll('{hours}', '5'),
      );
      final fallback = suggestionLine(
        SuggestionReason(fallback: true, recovering: [recovering('back', 3)]),
      );
      expect(fallback, startsWith(r.fallback));
      expect(fallback, contains('3'));
    });

    test('no reason, no line', () {
      expect(suggestionLine(SuggestionReason()), isEmpty);
    });
  });

  group('rotationWarningLines', () {
    test('one line per warning, the gap left unsaid', () {
      final check = RotationCheck(
        warnings: [
          RotationWarning(
            kind: RotationWarningKind.ROTATION_WARNING_KIND_GAP,
            muscleKeys: ['calves'],
          ),
          RotationWarning(
            kind: RotationWarningKind.ROTATION_WARNING_KIND_OVERLAP,
            templateIds: ['a', 'b'],
            shared: 3,
            of: 3,
          ),
        ],
      );
      expect(
        rotationWarningLines(check, {'a': 'Full Body', 'b': 'StrongLifts A'}),
        [
          r.overlap
              .replaceAll('{a}', 'Full Body')
              .replaceAll('{b}', 'StrongLifts A')
              .replaceAll('{shared}', '3')
              .replaceAll('{of}', '3'),
        ],
      );
      expect(rotationWarningLines(RotationCheck(), {}), isEmpty);
    });
  });

  group('additionLine', () {
    test('names the muscles; nothing added, no line', () {
      expect(
        additionLine(['calves', 'core']),
        r.adds.replaceAll('{muscles}', 'calves ${r.and} core'),
      );
      expect(additionLine([]), isEmpty);
    });

    test('additionsOf splits templates from library entries', () {
      final got = additionsOf(
        RotationCheck(
          additions: [
            RotationAddition(templateId: 't', muscleKeys: ['core']),
            RotationAddition(libraryId: 'lower', muscleKeys: ['calves']),
          ],
        ),
      );
      expect(got.templates, {
        't': ['core'],
      });
      expect(got.library, {
        'lower': ['calves'],
      });
      expect(additionsOf(null).templates, isEmpty);
    });
  });
}
