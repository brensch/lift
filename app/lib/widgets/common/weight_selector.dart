/// Picking a weight: the number, big and typeable; for a barbell the bar
/// drawn loaded, live, and the plates each side; for dumbbells that the
/// number is each dumbbell's and the pair's total, or that it is one
/// dumbbell; steps down and up the
/// lift's step or a big plate at a time; and a slider for the long way.
/// Used wherever a lift's weight is chosen.
library;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../logic/plate_calculator.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../theme/theme_spec.dart';
import '../plate_visualization.dart';

class WeightSelector extends StatefulWidget {
  /// The weight, in pounds (stored weights always are).
  final double weightLb;
  final ValueChanged<double> onChanged;

  /// A barbell: the bar and plates are shown, the big step is a big plate
  /// pair, and it never goes under the empty bar.
  final bool barbell;

  /// A dumbbell lift, done with one dumbbell or a pair: the number is one
  /// dumbbell's either way, and a pair's total is shown beside it.
  final Dumbbells dumbbells;

  /// The lift's step (lb), as its plan has it: the small step, and the
  /// grid the weight snaps to. 0 (bodyweight) steps a plate pair.
  final double stepLb;

  const WeightSelector({
    super.key,
    required this.weightLb,
    required this.onChanged,
    required this.stepLb,
    this.barbell = true,
    this.dumbbells = Dumbbells.none,
  });

  @override
  State<WeightSelector> createState() => _WeightSelectorState();
}

class _WeightSelectorState extends State<WeightSelector> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  /// The latest weight given out, so taps faster than a redraw add up.
  late double _current = widget.weightLb;

  @override
  void initState() {
    super.initState();
    _text.text = _shown(widget.weightLb);
    _focus.addListener(() {
      // Leaving the field settles what was typed onto the grid.
      if (!_focus.hasFocus) _set(_display(_current));
    });
  }

  @override
  void didUpdateWidget(WeightSelector old) {
    super.didUpdateWidget(old);
    // A step or the slider moved it: show that, unless it's being typed.
    if (old.weightLb != widget.weightLb) {
      _current = widget.weightLb;
      if (!_focus.hasFocus) _text.text = _shown(widget.weightLb);
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  WeightUnit get _unit => context.read<SettingsProvider>().weightUnit;
  bool get _kg => isMetricUnit(_unit);

  double _display(double lb) => displayWeightFromPounds(lb, _unit);
  String _shown(double lb) => formatWeight(lb, _unit);

  double get _small => widget.stepLb > 0
      ? (_display(widget.stepLb) * 100).round() / 100
      : (_kg ? 2.5 : 5);
  double get _big => widget.barbell ? (_kg ? 20 : 45) : (_kg ? 10 : 25);
  // A barbell goes under the bar on fixed barbells, down to the lightest.
  double get _min => widget.barbell ? lightestFixedBar(_unit) : 0;
  double get _max => _kg ? 300 : 650;

  /// [display] (in the display unit) snapped to the small step and in
  /// range, in pounds.
  double _settled(double display) {
    // A barbell's steps go up from the bar, whatever it weighs.
    final stepped = widget.barbell
        ? snapBarbell(
            display,
            _unit,
            bar: context.read<SettingsProvider>().barWeight,
            step: _small,
          )
        : (display / _small).round() * _small;
    final snapped = stepped.clamp(_min, _max);
    return poundsFromDisplayWeight(snapped.toDouble(), _unit);
  }

  /// Set from the display unit, snapped to the small step and in range.
  void _set(double display) {
    final lb = _settled(display);
    _current = lb;
    if (!_focus.hasFocus) _text.text = _shown(lb);
    widget.onChanged(lb);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final display = _display(widget.weightLb);

    Widget step(double by, {bool last = false}) => Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (_focus.hasFocus) _focus.unfocus();
            HapticFeedback.selectionClick();
            _set(_display(_current) + by);
          },
          child: Container(
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(
                right: last ? BorderSide.none : BorderSide(color: t.hairline),
              ),
            ),
            child: Text(
              '${by > 0 ? '+' : '−'}${plateLabel(by.abs())}',
              style: t.mono(
                TextStyle(
                  fontSize: t.size.title,
                  fontWeight: t.weight.bold,
                  color: t.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );

    // A section like any other: the full width, a line over it and its
    // last row's line under it.
    return Container(
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The number on the left (type it, or step and slide it below);
          // on the right the bar's end as it is loaded and the plates for
          // each side, in a block that never changes size.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      // As wide as its digits, and no wider than the room
                      // beside the plates: a long number scrolls in its
                      // field instead of running over them.
                      Flexible(
                        child: IntrinsicWidth(
                          child: TextField(
                            controller: _text,
                            focusNode: _focus,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: [
                              // A comma too: a decimal-comma keypad's mark.
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[0-9.,]'),
                              ),
                            ],
                            textAlign: TextAlign.left,
                            // What's typed stays as typed until the field is left,
                            // but what's given out is already settled: a save
                            // tapped with the keyboard up takes it as it is.
                            onChanged: (value) {
                              final typed = parseDisplayWeight(value);
                              if (typed != null) {
                                _current = _settled(typed);
                                widget.onChanged(_current);
                              }
                            },
                            onSubmitted: (_) => _focus.unfocus(),
                            style: t.mono(
                              TextStyle(
                                fontSize: t.size.displayLg,
                                fontWeight: t.weight.bold,
                                color: t.text,
                                height: 1.1,
                              ),
                            ),
                            decoration: const InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                              filled: false,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        weightUnitSuffix(unit),
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.title,
                            fontWeight: t.weight.bold,
                            color: t.muted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.barbell)
                  PlateSummary(weightLb: widget.weightLb)
                else if (widget.dumbbells != Dumbbells.none)
                  DumbbellSummary(
                    weightLb: widget.weightLb,
                    dumbbells: widget.dumbbells,
                  ),
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              border: RowLines(t.hairline, under: false),
            ),
            child: Row(
              children: [
                step(-_big),
                step(-_small),
                step(_small),
                step(_big, last: true),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            decoration: BoxDecoration(
              border: RowLines(t.hairline, under: false),
            ),
            child: Slider(
              value: display.clamp(_min, _max).toDouble(),
              min: _min,
              max: _max,
              // No `divisions`: a slider with them eases its thumb from one
              // notch to the next, which trails the finger. The weight is
              // settled onto the lift's steps in `_set` either way, so the
              // thumb still lands on them, at once.
              onChanged: (value) {
                if (_focus.hasFocus) _focus.unfocus();
                _set(value);
              },
            ),
          ),
        ],
      ),
    );
  }
}
