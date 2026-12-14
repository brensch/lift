/// The body-weight sheet: a weight typed in the user's unit, entered when
/// Save is tapped. Settings opens it.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart';
import '../../logic/weight_units.dart';
import '../../providers/body_provider.dart';
import '../../providers/settings_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/theme_spec.dart';
import '../../logic/clock.dart';

/// Ask for a body weight and enter it into the account, at the time Save
/// was tapped. Says so when it couldn't be kept.
Future<void> enterBodyWeight(BuildContext context) async {
  final bodyWeight = context.read<BodyProvider>();
  final unit = context.read<SettingsProvider>().weightUnit;
  final messenger = ScaffoldMessenger.of(context);
  final entered = await showModalBottomSheet<({double kg, int atMs})>(
    context: context,
    routeSettings: const RouteSettings(name: 'sheet/body-weight'),
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) =>
        _BodyWeightSheet(weightUnit: unit, currentBodyWeightKg: bodyWeight.kg),
  );
  if (entered == null) return;
  try {
    await bodyWeight.enter(entered.kg, atMs: entered.atMs);
  } catch (e) {
    debugPrint('Body weight save failed: $e');
    messenger.showSnackBar(
      SnackBar(content: Text(copy.settings.bodyWeightSaveFailed)),
    );
  }
}

class _BodyWeightSheet extends StatefulWidget {
  final WeightUnit weightUnit;
  final double currentBodyWeightKg;

  const _BodyWeightSheet({
    required this.weightUnit,
    required this.currentBodyWeightKg,
  });

  @override
  State<_BodyWeightSheet> createState() => _BodyWeightSheetState();
}

class _BodyWeightSheetState extends State<_BodyWeightSheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final isKg = isMetricUnit(widget.weightUnit);
    final currentDisplayValue = widget.currentBodyWeightKg > 0
        ? isKg
              ? widget.currentBodyWeightKg
              : kilogramsToPounds(widget.currentBodyWeightKg)
        : null;
    _controller = TextEditingController(
      text: currentDisplayValue != null
          ? currentDisplayValue.toStringAsFixed(1)
          : '',
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    // The tap's time is when it was weighed.
    final atMs = Clock.nowMs();
    final raw = parseDisplayWeight(_controller.text);
    if (raw == null || raw <= 0) {
      Navigator.pop(context);
      return;
    }
    final isKg = isMetricUnit(widget.weightUnit);
    final kg = isKg ? raw : poundsToKilograms(raw);
    FocusScope.of(context).unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.pop(context, (kg: kg, atMs: atMs));
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return SafeArea(
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          // Scrolls only when the keyboard leaves it too little room, so
          // otherwise a drag takes the sheet down.
          primary: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(child: AppTheme.sheetHandle(context, inset: 20)),
              Text(
                copy.settings.bodyWeight,
                style: TextStyle(
                  fontSize: context.tokens.size.subtitle,
                  fontWeight: context.tokens.weight.heavy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                copy.settings.bodyWeightBody,
                style: TextStyle(
                  fontSize: context.tokens.size.body,
                  color: cs.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _controller,
                style: context.tokens.mono(),
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  suffixText: weightUnitSuffix(widget.weightUnit),
                  border: const OutlineInputBorder(),
                  labelText: copy.settings.bodyWeightField,
                ),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  onPressed: _save,
                  child: Text(
                    copy.settings.save,
                    style: TextStyle(fontWeight: context.tokens.weight.heavy),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
