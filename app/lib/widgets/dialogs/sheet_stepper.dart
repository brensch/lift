/// The − value + steppers the workout's sheets share: a label over the
/// value between a square − and +, cells side by side with a hairline
/// between them.
library;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../common/flat.dart';

/// One stepper cell, filling its share of a row.
class SheetStepper extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onDown;
  final VoidCallback onUp;

  /// The row's last cell: no hairline after it.
  final bool last;

  const SheetStepper({
    super.key,
    required this.label,
    required this.value,
    required this.onDown,
    required this.onUp,
    this.last = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: BoxDecoration(
          border: Border(
            right: last ? BorderSide.none : BorderSide(color: t.hairline),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionLabel(label),
            const SizedBox(height: 10),
            Row(
              children: [
                StepButton(icon: AppIcons.remove, onTap: onDown),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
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
                StepButton(icon: AppIcons.add, onTap: onUp),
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
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Row(children: children),
    );
  }
}

/// A square − / + for the steppers.
class StepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const StepButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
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
          child: Icon(icon, size: t.size.title, color: t.text),
        ),
      ),
    );
  }
}

/// The step a rest moves by on its stepper, in seconds.
const int restStepSeconds = 15;
