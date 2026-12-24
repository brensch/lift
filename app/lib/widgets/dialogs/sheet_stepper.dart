/// The − value + steppers the workout's sheets share: a label over the
/// value, which can be typed in, between a square − and +, cells side by
/// side with a hairline between them.
library;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../common/flat.dart';

/// One stepper cell, filling its share of a row.
class SheetStepper extends StatelessWidget {
  final String label;
  final String value;

  /// Null: it can't be changed here, only read.
  final VoidCallback? onDown;
  final VoidCallback? onUp;

  /// The value as a whole number, and what takes one typed in instead: given
  /// out as it is typed. Null: it goes by its steps alone.
  final int? number;
  final ValueChanged<int>? onType;

  /// After the number while it is typed: " s".
  final String typedUnit;

  /// Tapping the label turns what it counts into something else (reps into
  /// seconds); [turnHint] says what, to a screen reader.
  final VoidCallback? onTurn;
  final String? turnHint;

  /// The row's last cell: no hairline after it.
  final bool last;

  const SheetStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onDown,
    required this.onUp,
    this.number,
    this.onType,
    this.typedUnit = '',
    this.onTurn,
    this.turnHint,
    this.last = false,
  });

  static const _labelBox = BoxConstraints(minHeight: 44);

  /// A step ends any typing: what it comes to is shown.
  static VoidCallback? _stepping(VoidCallback? step) => step == null
      ? null
      : () {
          FocusManager.instance.primaryFocus?.unfocus();
          step();
        };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final figures = t.mono(
      TextStyle(
        fontSize: t.size.titleLg,
        fontWeight: t.weight.bold,
        color: t.text,
      ),
    );
    return Expanded(
      child: Container(
        // The label's own box is tall enough to tap.
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
        decoration: BoxDecoration(
          border: Border(
            right: last ? BorderSide.none : BorderSide(color: t.hairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (onTurn == null)
              Container(
                constraints: _labelBox,
                alignment: Alignment.centerLeft,
                child: SectionLabel(label),
              )
            else
              Semantics(
                button: true,
                label: label,
                hint: turnHint,
                excludeSemantics: true,
                onTap: onTurn,
                child: InkWell(
                  onTap: onTurn,
                  child: Container(
                    constraints: _labelBox,
                    child: Row(
                      children: [
                        Flexible(child: SectionLabel(label)),
                        const SizedBox(width: 6),
                        Icon(
                          AppIcons.swap,
                          size: t.size.bodyLg,
                          color: t.muted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Row(
              children: [
                StepButton(
                  icon: AppIcons.remove,
                  onTap: _stepping(onDown),
                  label: copy.setForm.less.replaceAll('{what}', label),
                ),
                Expanded(
                  child: switch ((number, onType)) {
                    (final number?, final onType?) => _TypedValue(
                      label: label,
                      value: value,
                      number: number,
                      onType: onType,
                      unit: typedUnit,
                      style: figures,
                    ),
                    _ => FittedBox(
                      fit: BoxFit.scaleDown,
                      // Said as it changes, by whichever button.
                      child: Semantics(
                        liveRegion: true,
                        child: Text(value, style: figures),
                      ),
                    ),
                  },
                ),
                StepButton(
                  icon: AppIcons.add,
                  onTap: _stepping(onUp),
                  label: copy.setForm.more.replaceAll('{what}', label),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A stepper's value, typed in from a tap anywhere between its buttons. It
/// is a plain [number] while it is typed ("120"), and as it is said ("2:00")
/// once it isn't.
class _TypedValue extends StatefulWidget {
  final String label;
  final String value;
  final int number;
  final ValueChanged<int> onType;
  final String unit;
  final TextStyle style;

  const _TypedValue({
    required this.label,
    required this.value,
    required this.number,
    required this.onType,
    required this.unit,
    required this.style,
  });

  @override
  State<_TypedValue> createState() => _TypedValueState();
}

class _TypedValueState extends State<_TypedValue> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  /// The number when the typing began: what nothing typed goes back to.
  late int _before = widget.number;

  /// The next number given in is what was just typed, kept in range: the
  /// text stays as typed until it is left.
  bool _typing = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      setState(() {
        _before = widget.number;
        _text.text = _focus.hasFocus ? '${widget.number}' : widget.value;
        if (_focus.hasFocus) _selectAll();
      });
    });
  }

  @override
  void didUpdateWidget(_TypedValue old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus) {
      _text.text = widget.value;
    } else if (!_typing && old.number != widget.number) {
      // It counts something else now.
      _before = widget.number;
      _text.text = '${widget.number}';
      _selectAll();
    }
    _typing = false;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _selectAll() => _text.selection = TextSelection(
    baseOffset: 0,
    extentOffset: _text.text.length,
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: _focus.requestFocus,
    child: SizedBox(
      height: 44,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        // Said as a button changes it; typed, the keyboard says it.
        child: Semantics(
          label: widget.label,
          liveRegion: !_focus.hasFocus,
          child: IntrinsicWidth(
            child: TextField(
              controller: _text,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              textAlign: TextAlign.center,
              style: widget.style,
              onTap: _selectAll,
              // Given out as it's typed: a save tapped with the keyboard up
              // takes it as it is.
              onChanged: (typed) {
                _typing = true;
                widget.onType(int.tryParse(typed) ?? _before);
              },
              onSubmitted: (_) => _focus.unfocus(),
              decoration: InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
                filled: false,
                suffixText: _focus.hasFocus && widget.unit.isNotEmpty
                    ? widget.unit
                    : null,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A row of steppers, a hairline under it.
class SheetStepperRow extends StatelessWidget {
  final List<Widget> children;
  const SheetStepperRow({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      decoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Row(children: children),
    );
  }
}

/// A square − / + for the steppers.
class StepButton extends StatelessWidget {
  final IconData icon;

  /// Null: greyed, nothing to tap.
  final VoidCallback? onTap;

  /// What it does, to a screen reader: "Reps, more".
  final String? label;
  const StepButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.label,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: t.outline),
          borderRadius: t.brMd,
        ),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(
              icon,
              size: t.size.title,
              color: onTap == null ? t.muted : t.text,
              semanticLabel: label,
            ),
          ),
        ),
      ),
    );
  }
}

/// The step a rest moves by on its stepper, in seconds.
const int restStepSeconds = 15;
