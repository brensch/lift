/// The − value + steppers the workout's sheets share: a label over the
/// value between a square − and +, cells side by side with a hairline
/// between them.
library;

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
    this.onTurn,
    this.turnHint,
    this.last = false,
  });

  static const _labelBox = BoxConstraints(minHeight: 44);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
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
                  onTap: onDown,
                  label: copy.setForm.less.replaceAll('{what}', label),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    // Said as it changes, by whichever button.
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        value,
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.titleLg,
                            fontWeight: t.weight.bold,
                            color: t.text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                StepButton(
                  icon: AppIcons.add,
                  onTap: onUp,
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
