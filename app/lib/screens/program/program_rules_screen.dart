/// The program's own rules, by hand: how Home picks the workout it
/// suggests (by volume, in order, or by the day), the week a schedule
/// gives, the deload "deload now" runs, each muscle's weekly set target
/// and the hours it needs to recover. Nothing changes until Save.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/program_doc.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/phase_strip.dart' show weeksText;
import '../../widgets/program_lines.dart';
import 'rule_fields.dart';

class ProgramRulesScreen extends StatefulWidget {
  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const ProgramRulesScreen({super.key, this.loaded});

  @override
  State<ProgramRulesScreen> createState() => _ProgramRulesScreenState();
}

class _ProgramRulesScreenState extends State<ProgramRulesScreen>
    with Unsaved<ProgramRulesScreen> {
  @override
  Object? get editing => _doc?.doc;

  ProgramDoc? _doc;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
    }
  }

  Future<void> _load() async {
    final doc = await context.read<WorkoutProvider>().programDocument();
    if (mounted) setState(() => _show(doc));
  }

  void _show(Json doc) => _doc = ProgramDoc(doc);

  Json get _d => _doc!.doc;
  Json get _volume => _d['volume'] as Json;
  Json get _recovery => _d['recovery'] as Json;
  Json get _deload => _d['deload'] as Json;
  Json get _schedule => (_d['schedule'] ??= <String, dynamic>{}) as Json;

  Future<void> _save() async {
    // A schedule only counts for `next: schedule`; leave none behind.
    if (_d['next'] != 'schedule') _d['schedule'] = <String, dynamic>{};
    setState(() => _busy = true);
    final ok = await saveDocument(context, _d);
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      Navigator.pop(context);
    } else {
      await _load();
      if (mounted) setState(kept);
    }
  }

  List<(String, String, String)> get _ways {
    final r = copy.rules;
    return [
      ('volume', r.nextVolume, r.nextVolumeSub),
      ('sequence', r.nextSequence, r.nextSequenceSub),
      ('schedule', r.nextSchedule, r.nextScheduleSub),
    ];
  }

  /// A row that opens its number in a sheet.
  Widget _number(
    String label,
    num value, {
    required int min,
    required int max,
    int step = 1,
    required String Function(int) show,
    required void Function(int) set,
  }) => ProgramLine(
    label: label,
    labelWidth: _label,
    value: show(value.round()),
    onTap: () async {
      final picked = await askNumber(
        context,
        label,
        value.round(),
        min: min,
        max: max,
        step: step,
        show: show,
      );
      if (mounted && picked != value.round()) setState(() => set(picked));
    },
  );

  static const _label = 150.0;

  @override
  Widget build(BuildContext context) => guardUnsaved(_page(context));

  Widget _page(BuildContext context) {
    final r = copy.rules;
    return Scaffold(
      appBar: AppBar(title: PageTitle(r.homeRow), actions: const [AiButton()]),
      body: _doc == null
          ? const Center(child: CircularProgressIndicator())
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      const LetAiDoIt(),
                      ProgramLine(
                        label: r.nextHeading,
                        labelWidth: _label,
                        value: _ways.firstWhere((w) => w.$1 == _next).$2,
                        onTap: () async {
                          final picked = await askChoice(
                            context,
                            r.nextTitle,
                            selected: _next,
                            options: _ways,
                          );
                          if (picked == null || !mounted) return;
                          setState(() => _d['next'] = picked);
                        },
                      ),
                      if (_next == 'schedule') ..._week(),
                      // When the next is due (by schedule, on a day with
                      // nothing set: the volume rule's fallback).
                      _number(
                        r.restHours,
                        _d['rest_hours'] as num? ?? 48,
                        min: 0,
                        max: 336,
                        step: 12,
                        show: _hours,
                        set: (v) => _d['rest_hours'] = v,
                      ),
                      ProgramLine(
                        label: r.targetsHeading,
                        labelWidth: _label,
                        value: r.targetsRow
                            .replaceAll('{low}', '${_volume['target_low']}')
                            .replaceAll('{high}', '${_volume['target_high']}'),
                        onTap: _editTargets,
                      ),
                      _number(
                        r.recoveryDefault,
                        _recovery['default_hours'] as num,
                        min: 0,
                        max: 240,
                        step: 6,
                        show: _hours,
                        set: (v) => _recovery['default_hours'] = v,
                      ),
                      // What "deload now" runs without a phase that
                      // deloads.
                      _number(
                        r.deloadWeeks,
                        _deload['weeks'] as num,
                        min: 1,
                        max: 4,
                        show: weeksText,
                        set: (v) => _deload['weeks'] = v,
                      ),
                      _number(
                        r.deloadScale,
                        (_deload['scale'] as num) * 100,
                        min: 30,
                        max: 95,
                        step: 5,
                        show: (v) => '$v%',
                        set: (v) => _deload['scale'] = v / 100,
                      ),
                    ],
                  ),
                ),
                SaveBar(onSave: _save, busy: _busy, edited: edited),
              ],
            ),
    );
  }

  String get _next => _d['next'] as String? ?? 'volume';

  static String _hours(int hours) =>
      copy.rules.restHoursValue.replaceAll('{hours}', '$hours');

  /// Each day and its workout, picked in a sheet.
  List<Widget> _week() {
    final r = copy.rules;
    final days = [
      ('', r.scheduleRest, ''),
      for (final w in _doc!.workouts)
        (w['id'] as String, w['name'] as String, ''),
    ];
    return [
      for (final (i, key) in weekdayKeys.indexed)
        if (_schedule[key] as String? ?? '' case final id)
          ProgramLine(
            label: r.days[i],
            labelWidth: _label,
            value: days.where((d) => d.$1 == id).firstOrNull?.$2 ?? '',
            quiet: id.isEmpty,
            onTap: () async {
              final picked = await askChoice(
                context,
                r.days[i],
                selected: id,
                options: days,
              );
              if (picked == null || !mounted) return;
              setState(
                () => picked.isEmpty
                    ? _schedule.remove(key)
                    : _schedule[key] = picked,
              );
            },
          ),
    ];
  }

  /// The fewest and most sets a muscle should get in a week.
  Future<void> _editTargets() => showModalBottomSheet<void>(
    context: context,
    builder: (_) => StatefulBuilder(
      builder: (_, redraw) {
        final r = copy.rules;
        final low = (_volume['target_low'] as num).toInt();
        final high = (_volume['target_high'] as num).toInt();
        void set(String field, num v) {
          setState(() => _volume[field] = v.toInt());
          redraw(() {});
        }

        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetTop(title: r.targetsTitle),
              NumberRow(
                label: r.targetLow,
                value: low,
                min: 0,
                max: high,
                onChanged: (v) => set('target_low', v),
              ),
              NumberRow(
                label: r.targetHigh,
                value: high,
                min: low,
                max: 100,
                onChanged: (v) => set('target_high', v),
              ),
            ],
          ),
        );
      },
    ),
  );
}
