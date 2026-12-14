/// The program's progression, in one place: what every lift does unless
/// it says otherwise, then each lift in your workouts with its sets, reps
/// and how it moves, in plain words. Tap one to change it (its settings).
library;

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart' show PhaseStatus;
import '../../logic/exercises.dart';
import '../../logic/program_doc.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/program_lines.dart';
import 'settings_screen.dart';

class ProgressionScreen extends StatefulWidget {
  /// The program's document, read before this opened
  /// ([documentForEditor]): shown from the first frame.
  final Json? loaded;

  const ProgressionScreen({super.key, this.loaded});

  @override
  State<ProgressionScreen> createState() => _ProgressionScreenState();
}

class _ProgressionScreenState extends State<ProgressionScreen> {
  ProgramDoc? _doc;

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

  Future<void> _open(SettingsLevel level) async {
    await showSettings(context, level);
    await _load();
  }

  /// Sets and reps: `3×8–12`.
  static String _shape(Json s) => '${s['sets']}×${repsText(s['reps'])}';

  /// One line of settings at [level]'s lift (none: every lift): its usual
  /// sets and reps and how it moves, and in the phase's column what a
  /// running [phase] makes them.
  Widget _row(
    ProgramDoc doc,
    String label,
    SettingsLevel level,
    PhaseStatus? phase,
    WeightUnit unit,
  ) {
    final lift = level.lift;
    final usual = lift == null ? doc.defaults : doc.resolved(lift);
    final now = phase == null
        ? usual
        : lift == null
        ? {...usual, ...?doc.phase(phase.phaseId)?['settings'] as Json?}
        : doc.resolved(lift, phase: phase.phaseId);
    return ProgramLine(
      label: label,
      labelWidth: 140,
      strongLabel: true,
      value: _shape(usual),
      detail: ruleShort(usual['progression'] as Json, unit),
      phaseColumn: phase != null,
      now: _difference(usual, now, unit),
      // While a phase runs, the lift opens on that phase's tab: what is
      // done now.
      onTap: () => _open(
        phase == null ? level : SettingsLevel.phase(phase.phaseId, lift: lift),
      ),
    );
  }

  /// What [now] does differently from [usual], the first that differs in
  /// a few words: sets and reps, else the rest, the progression, the
  /// layout, the warmups; null when nothing does.
  static String? _difference(Json usual, Json now, WeightUnit unit) {
    bool differs(String f) => jsonEncode(now[f]) != jsonEncode(usual[f]);
    if (differs('sets') || differs('reps')) return _shape(now);
    if (differs('rest_seconds')) {
      final rest = (now['rest_seconds'] as num).toInt();
      return '${rest ~/ 60}:${(rest % 60).toString().padLeft(2, '0')}';
    }
    if (differs('progression')) {
      return ruleShort(now['progression'] as Json, unit);
    }
    if (differs('scheme')) return now['scheme'] as String;
    if (differs('warmups')) {
      return now['warmups'] == true ? copy.rules.on : copy.rules.off;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final r = copy.rules;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final doc = _doc;
    // The phase running in the programme's order; a deload now only
    // scales the weight.
    final phase = switch (context.watch<WorkoutProvider>().phase) {
      final p? when !p.detour && p.phaseId.isNotEmpty => p,
      _ => null,
    };
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(r.liftsTitle),
        actions: const [AiButton()],
      ),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                const LetAiDoIt(),
                ColumnHeads(
                  label: r.headLift,
                  value: r.versionUsual,
                  labelWidth: 140,
                  phase: phase?.name,
                ),
                _row(
                  doc,
                  r.settingsDefaultsTitle,
                  const SettingsLevel.defaults(),
                  phase,
                  unit,
                ),
                FlatHeading(r.liftsHeading),
                if (doc.trainedLifts().isEmpty)
                  FlatSection(child: Text(r.liftsEmpty)),
                for (final key in doc.trainedLifts())
                  _row(
                    doc,
                    exerciseName(key),
                    SettingsLevel.lift(key),
                    phase,
                    unit,
                  ),
              ],
            ),
    );
  }
}
