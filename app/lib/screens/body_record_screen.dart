/// The Record page, from Body: a field for the weight and one for each
/// measure, the last value of each as its hint, all saved together at the
/// tap of Save. Something new to measure is added here too.
library;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../logic/weight_units.dart';
import '../providers/body_provider.dart';
import '../providers/settings_provider.dart';
import '../services/error_modal_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'body_screen.dart' show measureValueText;
import '../logic/clock.dart';

/// Open the Record page: what it shows, Body has read already.
Future<void> openBodyRecord(BuildContext context) =>
    context.push('/body/record');

/// The longest a measure's name and unit may be (the core's limits).
const measureNameMax = 40;
const measureUnitMax = 12;

/// Whether [name] (trimmed) can name a measure beside the [taken] names
/// (lower case).
bool isMeasureName(String name, Set<String> taken) =>
    name.isNotEmpty &&
    name.length <= measureNameMax &&
    !taken.contains(name.toLowerCase());

/// A measure's name and unit, as two fields: for adding one and changing
/// one. [onChanged] is called (with a no-op) as either is typed.
class MeasureFields extends StatelessWidget {
  final TextEditingController name;
  final TextEditingController unit;
  final void Function(VoidCallback) onChanged;
  const MeasureFields({
    super.key,
    required this.name,
    required this.unit,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = copy.bodyRecord;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          key: const ValueKey('measure-name'),
          controller: name,
          autofocus: true,
          maxLength: measureNameMax,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
          onChanged: (_) => onChanged(() {}),
          decoration: InputDecoration(labelText: c.name, hintText: c.nameHint),
        ),
        TextField(
          key: const ValueKey('measure-unit'),
          controller: unit,
          maxLength: measureUnitMax,
          onChanged: (_) => onChanged(() {}),
          decoration: InputDecoration(labelText: c.unit, hintText: c.unitHint),
        ),
      ],
    );
  }
}

class BodyRecordScreen extends StatefulWidget {
  const BodyRecordScreen({super.key});

  @override
  State<BodyRecordScreen> createState() => _BodyRecordScreenState();
}

class _BodyRecordScreenState extends State<BodyRecordScreen> {
  /// The weight's field.
  final _weight = TextEditingController();

  /// Each measure's field, by its id; made as the measure first shows.
  final _fields = <String, TextEditingController>{};
  bool _saving = false;

  @override
  void dispose() {
    _weight.dispose();
    for (final f in _fields.values) {
      f.dispose();
    }
    super.dispose();
  }

  TextEditingController _field(String id) =>
      _fields.putIfAbsent(id, TextEditingController.new);

  static double? _number(String text) =>
      double.tryParse(text.trim().replaceAll(',', '.'));

  /// What is typed, or null when something typed isn't a number (or
  /// nothing is).
  ({double? weight, Map<String, double> values})? _entered() {
    double? weight;
    if (_weight.text.trim().isNotEmpty) {
      weight = parseDisplayWeight(_weight.text);
      if (weight == null || weight <= 0) return null;
    }
    final values = <String, double>{};
    for (final MapEntry(:key, :value) in _fields.entries) {
      if (value.text.trim().isEmpty) continue;
      final n = _number(value.text);
      if (n == null || !n.isFinite) return null;
      values[key] = n;
    }
    if (weight == null && values.isEmpty) return null;
    return (weight: weight, values: values);
  }

  Future<void> _save() async {
    // The tap's time is when it was measured.
    final atMs = Clock.nowMs();
    final entered = _entered();
    if (entered == null) return;
    final unit = context.read<SettingsProvider>().weightUnit;
    final body = context.read<BodyProvider>();
    final weight = entered.weight;
    setState(() => _saving = true);
    try {
      await body.record(
        atMs: atMs,
        weightKg: weight == null
            ? null
            : isMetricUnit(unit)
            ? weight
            : poundsToKilograms(weight),
        values: entered.values,
      );
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      ErrorModalService.showError(
        copy.bodyRecord.failed.replaceAll('{error}', sayError(e)),
      );
    }
  }

  /// Start measuring something new: its field shows at once.
  Future<void> _add() async {
    final body = context.read<BodyProvider>();
    final added = await showDialog<({String name, String unit})>(
      context: context,
      builder: (_) => _AddDialog(
        taken: {for (final m in body.measures) m.name.toLowerCase()},
      ),
    );
    if (added == null) return;
    try {
      await body.addMeasure(added.name, added.unit);
    } catch (e) {
      ErrorModalService.showError(
        copy.bodyRecord.failed.replaceAll('{error}', sayError(e)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.bodyRecord;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final body = context.watch<BodyProvider>();
    final kg = body.kg;

    Widget field({
      required Key key,
      required TextEditingController controller,
      required String label,
      required String unit,
      String? last,
    }) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: TextField(
        key: key,
        controller: controller,
        style: t.mono(),
        keyboardType: const TextInputType.numberWithOptions(
          decimal: true,
          signed: true,
        ),
        textInputAction: TextInputAction.next,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: label,
          hintText: last == null ? null : c.last.replaceAll('{value}', last),
          suffixText: unit.isEmpty ? null : unit,
          border: const OutlineInputBorder(),
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            8,
            16,
            12 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: FilledButton(
            key: const ValueKey('body-record-save'),
            onPressed: !_saving && _entered() != null ? _save : null,
            child: Text(c.save),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          field(
            key: const ValueKey('body-record-weight'),
            controller: _weight,
            label: copy.body.weight,
            unit: weightUnitSuffix(unit),
            last: kg > 0
                ? measureValueText(
                    isMetricUnit(unit) ? kg : kilogramsToPounds(kg),
                  )
                : null,
          ),
          for (final m in body.measures)
            field(
              key: ValueKey('body-record-${m.id}'),
              controller: _field(m.id),
              label: m.name,
              unit: m.unit,
              last: m.readings.isEmpty
                  ? null
                  : measureValueText(m.readings.last.value),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const ValueKey('body-record-add'),
                onPressed: _add,
                icon: const Icon(AppIcons.add),
                label: Text(c.add),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddDialog extends StatefulWidget {
  /// The names already measured, lower case.
  final Set<String> taken;
  const _AddDialog({required this.taken});

  @override
  State<_AddDialog> createState() => _AddDialogState();
}

class _AddDialogState extends State<_AddDialog> {
  final _name = TextEditingController();
  final _unit = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.bodyRecord;
    final name = _name.text.trim();
    return AlertDialog(
      title: Text(c.addTitle),
      content: MeasureFields(name: _name, unit: _unit, onChanged: setState),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(copy.body.cancel),
        ),
        FilledButton(
          key: const ValueKey('measure-add'),
          onPressed: isMeasureName(name, widget.taken)
              ? () => Navigator.of(
                  context,
                ).pop((name: name, unit: _unit.text.trim()))
              : null,
          child: Text(c.addConfirm),
        ),
      ],
    );
  }
}
