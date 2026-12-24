/// The rows a lift's page and a set's page share: its number (reps, or
/// seconds), its rest (or how often a set starts), and its pace.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/session_state.dart' show formatRestClock;
import '../../logic/set_form.dart';
import '../../logic/set_labels.dart' show paceText;
import '../../theme/theme_spec.dart';
import 'sheet_stepper.dart';

class SetFormFields extends StatelessWidget {
  final SetForm form;

  /// As it was when the page opened: what turning a measure back returns to.
  final SetForm from;

  /// Changes [form], and draws the page again.
  final void Function(VoidCallback) change;

  /// The sets, before the reps: a lift's page has them.
  final Widget? sets;

  /// Whether the number may be changed (not while a lift finds its weight).
  final bool counted;

  /// Whether the newer ways of doing a set are offered: seconds, a set every
  /// so often, a pace.
  final bool options;

  /// What the rest is called ("Rest", "Rest after").
  final String restLabel;

  /// The least the number goes to: a done set can have been none.
  final int least;

  const SetFormFields({
    this.least = 1,
    super.key,
    required this.form,
    required this.from,
    required this.change,
    this.sets,
    this.counted = true,
    required this.options,
    required this.restLabel,
  });

  void _step(int by) =>
      change(() => form.stepCount(by, least: least, oneByOne: least == 0));

  /// A set every so often is one of the newer ways: shown, not changed,
  /// where they aren't offered.
  bool get _rests => options || form.every == 0;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.setForm;
    final reps = form.measure == Measure.MEASURE_UNSPECIFIED;
    final paced = options && counted && reps;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (counted)
          SheetStepperRow(
            children: [
              ?sets,
              SheetStepper(
                label: switch (form.measure) {
                  Measure.MEASURE_SECONDS => c.seconds,
                  Measure.MEASURE_METRES => c.metres,
                  _ => c.reps,
                },
                value: '${form.count}',
                number: form.count,
                onType: (n) => change(() => form.typeCount(n, least: least)),
                onTurn: options
                    ? () => change(() => form.turnMeasure(from))
                    : null,
                turnHint: reps ? c.toSeconds : c.toReps,
                onDown: () => _step(-1),
                onUp: () => _step(1),
                last: true,
              ),
            ],
          ),
        SheetStepperRow(
          children: [
            SheetStepper(
              label: form.every > 0 ? c.every : restLabel,
              value: formatRestClock(form.every > 0 ? form.every : form.rest),
              number: form.every > 0 ? form.every : form.rest,
              onType: _rests ? (n) => change(() => form.typeRest(n)) : null,
              typedUnit: c.typedSeconds,
              onTurn: options && counted
                  ? () => change(() => form.turnRest(from))
                  : null,
              turnHint: form.every > 0 ? c.toRest : c.toEvery,
              onDown: _rests ? () => change(() => form.stepRest(-1)) : null,
              onUp: _rests ? () => change(() => form.stepRest(1)) : null,
              last: !paced,
            ),
            if (paced)
              SheetStepper(
                label: c.pace,
                value: form.repMs == 0
                    ? c.paceOff
                    : c.paceValue.replaceAll('{seconds}', paceText(form.repMs)),
                number: form.repMs ~/ 1000,
                onType: (n) => change(() => form.typePace(n)),
                typedUnit: c.typedSeconds,
                onDown: () => change(() => form.stepPace(-1)),
                onUp: () => change(() => form.stepPace(1)),
                last: true,
              ),
          ],
        ),
        if (paced && form.repMs > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Text(
              c.paceNote,
              style: TextStyle(fontSize: t.size.small, color: t.muted),
            ),
          ),
      ],
    );
  }
}
