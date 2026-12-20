/// A set layout's steps, by hand: each step's kind of set, how many, reps,
/// share of the working weight, AMRAP, reps-in-reserve target, rest and
/// EMOM, as the guide's `schemes` has them. Returns the steps on Save; the
/// lift screen makes them the lift's own layout. Fields this screen
/// doesn't show (`on_miss`) are kept as they were.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../logic/program_doc.dart';
import '../../theme/app_icons.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/program_lines.dart';
import 'rule_fields.dart';

/// Edit a copy of [steps]; the new steps, or null when backed out of.
Future<List<Json>?> editSchemeSteps(BuildContext context, List<Json> steps) =>
    Navigator.of(context).push(
      MaterialPageRoute<List<Json>>(
        settings: const RouteSettings(name: '/scheme-steps'),
        builder: (_) => SchemeEditorScreen(steps: steps),
      ),
    );

class SchemeEditorScreen extends StatefulWidget {
  final List<Json> steps;
  const SchemeEditorScreen({super.key, required this.steps});

  @override
  State<SchemeEditorScreen> createState() => _SchemeEditorScreenState();
}

class _SchemeEditorScreenState extends State<SchemeEditorScreen>
    with Unsaved<SchemeEditorScreen> {
  @override
  Object? get editing => _steps;

  late final List<Json> _steps = [
    for (final s in widget.steps) Map<String, dynamic>.of(s),
  ];

  bool get _restTaken => _steps.any((s) => s['count'] == 'rest');

  String _role(String role) {
    final r = copy.rules;
    return switch (role) {
      'top' => r.roleTop,
      'backoff' => r.roleBackoff,
      'drop' => r.roleDrop,
      'mini' => r.roleMini,
      _ => r.roleWorking,
    };
  }

  @override
  Widget build(BuildContext context) => guardUnsaved(_page(context));

  Widget _page(BuildContext context) {
    final r = copy.rules;
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(r.stepsTitle),
        actions: const [AiButton()],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                const LetAiDoIt(),
                for (final (i, s) in _steps.indexed)
                  ProgramLine(
                    label: r.cycleStep.replaceAll('{n}', '${i + 1}'),
                    labelWidth: 72,
                    value: schemeSentence({
                      'steps': [s],
                    }),
                    onTap: () => _edit(i),
                  ),
                FlatRow(
                  icon: AppIcons.addCircle,
                  label: r.addStep,
                  onTap: () {
                    setState(() => _steps.add({'role': 'working', 'count': 1}));
                    _edit(_steps.length - 1);
                  },
                ),
              ],
            ),
          ),
          SaveBar(
            edited: edited,
            onSave: _steps.isEmpty
                ? null
                : () => Navigator.pop(context, _steps),
          ),
        ],
      ),
    );
  }

  /// A step, changed in a sheet.
  Future<void> _edit(int i) => editRows(
    context,
    copy.rules.cycleStep.replaceAll('{n}', '${i + 1}'),
    change: setState,
    rows: (sheet, redraw) =>
        // Taken out, the sheet is on its way down.
        i < _steps.length ? _step(i, sheet, redraw) : const [],
  );

  Future<void> _pickRole(Json s, void Function(VoidCallback) redraw) async {
    final role = await askChoice(
      context,
      copy.rules.stepKind,
      selected: s['role'] as String,
      options: [for (final role in stepRoles) (role, _role(role), '')],
    );
    if (role == null || !mounted) return;
    redraw(() {
      s['role'] = role;
      if (!const ['working', 'top', 'backoff'].contains(role) &&
          s['count'] == 'rest') {
        s['count'] = 1;
      }
    });
  }

  List<Widget> _step(
    int i,
    BuildContext sheet,
    void Function(VoidCallback) redraw,
  ) {
    final r = copy.rules;
    final s = _steps[i];
    void set(String k, Object? v) => redraw(() {
      if (v == null) {
        s.remove(k);
      } else {
        s[k] = v;
      }
    });
    final main = const ['working', 'top', 'backoff'].contains(s['role']);
    final rest = s['count'] == 'rest';
    return [
      ProgramLine(
        label: r.stepKind,
        value: _role(s['role'] as String),
        onTap: () => _pickRole(s, redraw),
      ),
      if (main && (rest || !_restTaken))
        SwitchRow(
          label: r.countRest,
          value: rest,
          onChanged: (v) => set('count', v ? 'rest' : 1),
        ),
      if (!rest)
        NumberRow(
          label: r.count,
          value: s['count'] as num,
          min: 0,
          max: 20,
          onChanged: (v) => set('count', v),
        ),
      NumberRow(
        label: r.stepReps,
        value: s['reps'] as num? ?? 0,
        min: 0,
        max: 100,
        onChanged: (v) => set('reps', v == 0 ? null : v),
      ),
      NumberRow(
        label: r.fraction,
        value: ((s['fraction'] as num? ?? 1) * 100).round(),
        min: 5,
        max: 150,
        step: 5,
        onChanged: (v) => set('fraction', v == 100 ? null : v / 100),
      ),
      SwitchRow(
        label: r.amrap,
        value: s['amrap'] == true,
        onChanged: (v) => set('amrap', v ? true : null),
      ),
      NumberRow(
        label: r.rir,
        value: s['rir'] as num? ?? -1,
        min: -1,
        max: 5,
        show: (v) => v < 0 ? '—' : '$v',
        onChanged: (v) => set('rir', v < 0 ? null : v),
      ),
      NumberRow(
        label: r.stepRest,
        value: s['rest_seconds'] as num? ?? 0,
        min: 0,
        max: 1800,
        step: 15,
        onChanged: (v) => set('rest_seconds', v == 0 ? null : v),
      ),
      NumberRow(
        label: r.every,
        value: s['every_seconds'] as num? ?? 0,
        min: 0,
        max: 600,
        step: 10,
        show: (v) => v == 0 ? '—' : '${v}s',
        onChanged: (v) =>
            set('every_seconds', v == 0 ? null : (v < 10 ? 10 : v)),
      ),
      if (_steps.length > 1)
        FlatRow(
          icon: AppIcons.delete,
          label: r.removeStep,
          chevron: false,
          onTap: () {
            Navigator.pop(sheet);
            setState(() => _steps.removeAt(i));
          },
        ),
    ];
  }
}
