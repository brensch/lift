/// The program's progression, in one place: what every lift does unless
/// it says otherwise, then each lift in your workouts with its sets, reps
/// and how it moves, in plain words. Tap one to change it (its settings).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../logic/exercises.dart';
import '../../logic/program_doc.dart';
import '../../providers/settings_provider.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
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

  /// Settings in two lines: `3×8–12 · 2:00 rest`, then how it moves.
  static String _summary(Json s, WeightUnit unit) {
    final sets = (s['sets'] as num).toInt();
    final rest = (s['rest_seconds'] as num).toInt();
    final clock = '${rest ~/ 60}:${(rest % 60).toString().padLeft(2, '0')}';
    return '${copy.rules.settingsLine.replaceAll('{sets}', '$sets').replaceAll('{reps}', repsText(s['reps'])).replaceAll('{rest}', clock)}\n'
        '${ruleSentence(s['progression'] as Json, sets, s['reps'], unit)}';
  }

  @override
  Widget build(BuildContext context) {
    final r = copy.rules;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final doc = _doc;
    return Scaffold(
      appBar: AppBar(title: PageTitle(r.liftsTitle)),
      body: doc == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: EdgeInsets.zero,
              children: [
                const LetAiDoIt(),
                FlatRow(
                  label: r.settingsDefaultsTitle,
                  subtitle: _summary(doc.defaults, unit),
                  onTap: () => _open(const SettingsLevel.defaults()),
                ),
                FlatHeading(r.liftsHeading),
                if (doc.trainedLifts().isEmpty)
                  FlatSection(child: Text(r.liftsEmpty)),
                for (final key in doc.trainedLifts())
                  FlatRow(
                    label: exerciseName(key),
                    subtitle: _summary(doc.resolved(key), unit),
                    onTap: () => _open(SettingsLevel.lift(key)),
                  ),
              ],
            ),
    );
  }
}
