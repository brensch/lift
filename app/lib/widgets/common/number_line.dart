/// A number set on its own line: the one way the app edits a number in a
/// range. Nothing opens: a slider across the line and a box to type in,
/// kept in step, and the number is kept once it settles.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/theme_spec.dart';
import 'flat.dart';

/// [label] over a slider from [min] to [max] in steps of [step], with a
/// box beside it to type the number in. [onChanged] gets the number once
/// it settles (the slider let go, the box done or left), never on each
/// tick of a drag. Typed, it is held to [min]–[max]. A range too wide for
/// a slider to pick from (over [sliderStops] steps) is the box alone.
/// [show] is how the number reads while it is dragged; [detail] follows
/// the label, small; [trailing] sits at the line's end; [quiet] greys the
/// number, as a borrowed value's is.
class NumberLine extends StatefulWidget {
  final String label;
  final num value;
  final num min;
  final num max;
  final num step;

  /// The slider's own ends, where they are wider than [min] to [max]: two
  /// lines that hold each other in are drawn on one scale.
  final (num, num)? scale;
  final String Function(num)? show;
  final ValueChanged<num> onChanged;
  final String? detail;
  final Widget? trailing;
  final bool quiet;

  /// Under the slider, small: what the number means.
  final String? note;

  /// Whether a number typed is passed on with each figure, not only when the
  /// box is left: as near to it as [min] to [max] allow.
  final bool live;

  const NumberLine({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.step = 1,
    this.scale,
    this.show,
    this.detail,
    this.trailing,
    this.quiet = false,
    this.note,
    this.live = false,
  });

  /// The most steps a slider is given; past this it's the box alone.
  static const sliderStops = 200;

  @override
  State<NumberLine> createState() => _NumberLineState();
}

class _NumberLineState extends State<NumberLine> {
  late num _shown = widget.value;
  late final _box = TextEditingController(text: _plain(widget.value));
  final _focus = FocusNode();
  bool _dragging = false;

  /// The last number passed on (or given): a settle that lands on it again
  /// passes nothing.
  late num _passed = widget.value;

  /// Whole numbers only: a whole step from a whole start.
  bool get _whole => widget.step is int && widget.min is int;

  (num, num) get _ends => widget.scale ?? (widget.min, widget.max);

  int get _stops => ((_ends.$2 - _ends.$1) / widget.step).round();

  bool get _slides => _stops > 0 && _stops <= NumberLine.sliderStops;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _typed();
    });
  }

  @override
  void didUpdateWidget(NumberLine old) {
    super.didUpdateWidget(old);
    _passed = widget.value;
    if (!_dragging && !_focus.hasFocus && widget.value != _shown) {
      _shown = widget.value;
      _box.text = _plain(widget.value);
    }
  }

  @override
  void dispose() {
    _box.dispose();
    _focus.dispose();
    super.dispose();
  }

  num _clamp(num v) =>
      v < widget.min ? widget.min : (v > widget.max ? widget.max : v);

  num _tidy(num v) => _whole ? v.round() : (v * 1000).roundToDouble() / 1000;

  static String _plain(num v) {
    if (v % 1 == 0) return v.toInt().toString();
    var s = v.toStringAsFixed(2);
    while (s.endsWith('0')) {
      s = s.substring(0, s.length - 1);
    }
    return s;
  }

  /// [v] kept: shown in both, and passed on when it's new.
  void _keep(num v) {
    final kept = _tidy(_clamp(v));
    setState(() => _shown = kept);
    _box.text = _plain(kept);
    if (kept == _passed) return;
    _passed = kept;
    widget.onChanged(kept);
  }

  /// A figure typed in the box, which is left as it is.
  void _typing(String text) {
    final typed = num.tryParse(text.trim());
    if (typed == null) return;
    final v = _tidy(typed.clamp(widget.min, widget.max));
    if (v == _passed) return;
    setState(() => _shown = _passed = v);
    widget.onChanged(_shown);
  }

  /// What's in the box, kept; back to the number when it's empty.
  void _typed() {
    final v = num.tryParse(_box.text.trim());
    if (v == null) {
      _box.text = _plain(_shown);
      return;
    }
    _keep(v);
  }

  /// A slider's place, on the nearest step.
  num _snap(double v) => _tidy(
    _clamp(_ends.$1 + ((v - _ends.$1) / widget.step).round() * widget.step),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final words = TextStyle(fontSize: t.size.body, color: t.text);
    final label = Text.rich(
      TextSpan(
        children: [
          TextSpan(text: widget.label, style: words),
          if (widget.detail case final detail?)
            TextSpan(
              text: '  $detail',
              style: TextStyle(fontSize: t.size.small, color: t.muted),
            ),
        ],
      ),
    );
    final box = SizedBox(
      width: 76,
      child: Semantics(label: widget.label, child: _field(t)),
    );
    // Back with the box still in hand keeps what was typed, as leaving it
    // any other way does.
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop && _focus.hasFocus) _typed();
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(FlatSection.margin, 8, 8, 8),
        decoration: BoxDecoration(border: RowLines(t.hairline)),
        child: _slides
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(child: label),
                      ?widget.trailing,
                    ],
                  ),
                  Row(
                    children: [
                      Expanded(child: _slider(t)),
                      box,
                      // To the page's margin.
                      const SizedBox(width: FlatSection.margin - 8),
                    ],
                  ),
                  if (widget.note case final note?)
                    Padding(
                      padding: const EdgeInsets.only(right: 8, bottom: 4),
                      child: Text(
                        note,
                        style: TextStyle(
                          fontSize: t.size.small,
                          color: t.muted,
                        ),
                      ),
                    ),
                ],
              )
            : Row(
                children: [
                  Expanded(child: label),
                  box,
                  ?widget.trailing,
                ],
              ),
      ),
    );
  }

  Widget _slider(ThemeSpec t) {
    final min = _ends.$1.toDouble();
    final max = _ends.$2.toDouble();
    final at = _clamp(_shown).toDouble();
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        activeTrackColor: t.primary,
        inactiveTrackColor: t.hairline,
        thumbColor: t.primary,
        overlayColor: t.primary.withValues(alpha: 0.12),
        activeTickMarkColor: Colors.transparent,
        inactiveTickMarkColor: Colors.transparent,
        valueIndicatorColor: t.primary,
        valueIndicatorTextStyle: TextStyle(
          color: t.onPrimary,
          fontWeight: t.weight.bold,
        ),
      ),
      child: Slider(
        value: at,
        min: min,
        max: max,
        divisions: _stops,
        label: widget.show?.call(_shown) ?? _plain(_shown),
        onChangeStart: (_) => _dragging = true,
        onChanged: (v) {
          final snapped = _snap(v);
          setState(() => _shown = snapped);
          _box.text = _plain(snapped);
        },
        onChangeEnd: (v) {
          _dragging = false;
          _keep(_snap(v));
        },
      ),
    );
  }

  Widget _field(ThemeSpec t) {
    final signed = widget.min < 0;
    return TextField(
      key: const Key('number-line-box'),
      controller: _box,
      focusNode: _focus,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.numberWithOptions(
        decimal: !_whole,
        signed: signed,
      ),
      textInputAction: TextInputAction.done,
      inputFormatters: [
        if (_whole && !signed)
          FilteringTextInputFormatter.digitsOnly
        else
          FilteringTextInputFormatter.allow(
            RegExp(_whole ? r'[-\d]' : (signed ? r'[-\d.]' : r'[\d.]')),
          ),
      ],
      style: t.mono(
        TextStyle(
          fontSize: t.size.bodyLg,
          fontWeight: t.weight.bold,
          color: widget.quiet ? t.muted : t.text,
        ),
      ),
      decoration: const InputDecoration(
        isDense: true,
        border: OutlineInputBorder(),
        contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      ),
      onChanged: widget.live ? _typing : null,
      onSubmitted: (_) => _typed(),
      onTapOutside: (_) => _focus.unfocus(),
    );
  }
}
