/// Picking a weight: the number, big and typeable; for a barbell the bar
/// drawn loaded, live, and the plates each side; for dumbbells that the
/// number is each dumbbell's and the pair's total, or that it is one
/// dumbbell; steps down and up; and a slider for the long way. The slider
/// keeps to the lift's step; a weight typed in stays as it was typed.
/// Used wherever a lift's weight is chosen.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../logic/plate_calculator.dart';
import '../../logic/weight_units.dart';
import '../../providers/settings_provider.dart';
import '../../theme/theme_spec.dart';
import '../plate_visualization.dart';

/// What the field takes: digits, and two decimals.
final _number = RegExp(r'^\d*[.,]?\d{0,2}$');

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

  /// The lift's step (lb), as its plan has it: a small step, and the grid
  /// the slider keeps to. 0 (bodyweight) steps a plate pair.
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
      if (_focus.hasFocus) return;
      // What was typed stays, unless it isn't a weight or is out of range.
      final typed = parseDisplayWeight(_text.text);
      _text.text = typed != null && typed == _inRange(typed)
          ? plateLabel(typed)
          : _shown(_current);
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

  /// The small steps, the finest first: one above the other.
  List<double> get _smalls => widget.barbell
      ? [min(2.5, _small), 5]
      : _small > 2.5
      ? [2.5, _small]
      : [_small];
  double get _big => widget.barbell ? (_kg ? 20 : 45) : (_kg ? 10 : 25);
  // A barbell goes under the bar on fixed barbells, down to the lightest.
  double get _min => widget.barbell ? lightestFixedBar(_unit) : 0;
  double get _max => _kg ? 300 : 650;

  double get _bar => context.read<SettingsProvider>().barWeight;

  double _inRange(double display) => display.clamp(_min, _max).toDouble();

  /// Give out [display] (in the display unit), kept in range.
  void _set(double display) {
    _current = poundsFromDisplayWeight(_inRange(display), _unit);
    if (!_focus.hasFocus) _text.text = _shown(_current);
    widget.onChanged(_current);
  }

  /// A tap on a step: exactly that much more or less, under the bar too.
  void _step(double by) => _set(_display(_current) + by);

  /// The slider at [display]: the nearest of the lift's steps. A barbell's
  /// go up from the bar, whatever it weighs.
  void _slide(double display) => _set(
    widget.barbell
        ? snapBarbell(display, _unit, bar: _bar, step: _small)
        : (display / _small).round() * _small,
  );

  /// The number's style and the width "187.5" takes in it, the caret with
  /// it: at most [room], if that takes a smaller size.
  (TextStyle, double) _figures(ThemeSpec t, double room) {
    TextStyle sized(double size) => t.mono(
      TextStyle(
        fontSize: size,
        fontWeight: t.weight.bold,
        color: t.text,
        height: 1.1,
      ),
    );
    double widthIn(TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: '187.5', style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final width = painter.width + 8;
      painter.dispose();
      return width;
    }

    final size = t.size.displayLg * 0.76;
    final full = widthIn(sized(size));
    final style = sized(size * (room / full).clamp(0.5, 1));
    return (style, widthIn(style));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final display = _display(widget.weightLb);

    // Two small steps stand one over the other, the big ones as tall as both.
    final smalls = _smalls;
    final stacked = smalls.length > 1;
    final tall = stacked ? 2 * 48.0 + 1 : 52.0;
    Widget step(double by, {double? height, bool last = false}) => SizedBox(
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (_focus.hasFocus) _focus.unfocus();
            HapticFeedback.selectionClick();
            _step(by);
          },
          child: Container(
            height: height ?? tall,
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

    // One size whatever the number, that "187.5" fits beside the plates in,
    // and its room kept whether there is a decimal or not.
    final beside = widget.barbell ? PlateSummary.width : 160;
    final (figures, width) = _figures(
      t,
      MediaQuery.sizeOf(context).width - 2 * 16 - beside - 40,
    );

    Widget smallSteps(int sign) => Column(
      children: [
        for (final (i, by) in smalls.indexed) ...[
          if (i > 0) Container(height: 1, color: t.hairline),
          step(sign * by, height: stacked ? 48 : null),
        ],
      ],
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
                      // Room for "187.5" always, so the unit stays put as a
                      // decimal comes and goes; and no wider than the room
                      // beside the plates: a long number scrolls in its
                      // field instead of running over them.
                      Flexible(
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minWidth: width),
                          child: IntrinsicWidth(
                            child: TextField(
                              controller: _text,
                              focusNode: _focus,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: [
                                // Any number, to the two decimals the app
                                // shows. A comma too: a decimal-comma keypad's
                                // mark.
                                TextInputFormatter.withFunction(
                                  (old, typed) => _number.hasMatch(typed.text)
                                      ? typed
                                      : old,
                                ),
                              ],
                              textAlign: TextAlign.left,
                              // Given out as it's typed: a save tapped with the
                              // keyboard up takes it as it is.
                              onChanged: (value) {
                                final typed = parseDisplayWeight(value);
                                if (typed != null) _set(typed);
                              },
                              onSubmitted: (_) => _focus.unfocus(),
                              style: figures,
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
                Expanded(child: step(-_big)),
                Expanded(child: smallSteps(-1)),
                Expanded(child: smallSteps(1)),
                Expanded(child: step(_big, last: true)),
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
              // settled onto the lift's steps in `_slide` either way, so the
              // thumb still lands on them, at once.
              onChanged: (value) {
                if (_focus.hasFocus) _focus.unfocus();
                _slide(value);
              },
            ),
          ),
        ],
      ),
    );
  }
}
