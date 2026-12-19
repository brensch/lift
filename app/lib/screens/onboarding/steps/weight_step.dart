/// Setup: bodyweight, for calories. Optional. Words in app/copy.yaml.
library;

import 'package:material_ui/material_ui.dart';

import '../../../gen/copy.dart';
import '../../../gen/workout/v1/settings.pb.dart';
import '../../../logic/weight_units.dart';
import '../../../theme/theme_spec.dart';
import '../../../widgets/common/flat.dart';
import '../widgets/onboarding_page.dart';

class WeightStep extends StatefulWidget {
  final WeightUnit unit;
  final TextEditingController controller;
  final VoidCallback onBack;
  final VoidCallback onNext;

  /// Health's weight into the box; null: no button (no Health on this
  /// device, or the app may read it already).
  final Future<void> Function()? onFromHealth;

  /// The phone's name for its Health, on that button.
  final String healthName;

  const WeightStep({
    super.key,
    required this.unit,
    required this.controller,
    required this.onBack,
    required this.onNext,
    this.onFromHealth,
    this.healthName = '',
  });

  @override
  State<WeightStep> createState() => _WeightStepState();
}

class _WeightStepState extends State<WeightStep> {
  bool _getting = false;

  Future<void> _fromHealth() async {
    setState(() => _getting = true);
    await widget.onFromHealth!();
    if (mounted) setState(() => _getting = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = copy.onboarding.weight;
    return OnboardingPage(
      title: t.title,
      body: t.body,
      bigBody: true,
      onBack: widget.onBack,
      primary: OnboardingNext(
        label: copy.onboarding.next,
        onPressed: widget.onNext,
      ),
      children: [
        FlatSection(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.onFromHealth != null) ...[
                SizedBox(
                  height: 56,
                  child: FilledButton(
                    onPressed: _getting ? null : _fromHealth,
                    child: Text(
                      t.fromHealth.replaceAll('{store}', widget.healthName),
                      style: TextStyle(fontWeight: context.tokens.weight.heavy),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TextField(
                controller: widget.controller,
                style: context.tokens.mono(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: t.field,
                  suffixText: weightUnitSuffix(widget.unit),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin,
            10,
            FlatSection.margin,
            0,
          ),
          child: Text(
            t.note,
            style: TextStyle(
              fontSize: context.tokens.size.small,
              height: 1.4,
              color: context.tokens.muted,
            ),
          ),
        ),
      ],
    );
  }
}
