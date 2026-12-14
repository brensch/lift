/// Sort lifts: the exercises an import brought in that none of the
/// person's lifts was. Each was made a lift of its own and is held until
/// someone says what it is: one of the other lifts after all (its
/// workouts go with it) or a lift of its own, whose muscles they then
/// check. Their AI can do the same (the MCP's sort_lift). Opened after an
/// import, and from Import/Export while any wait.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../logic/exercises.dart';
import '../providers/workout_provider.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/dialogs/confirm_dialog.dart';
import 'other_app_import_screen.dart' show pickLift;
import 'program/exercise_edit_screen.dart' show editExercise;

class SortLiftsScreen extends StatefulWidget {
  /// What the import that led here did, said first; or null.
  final String? done;

  const SortLiftsScreen({super.key, this.done});

  @override
  State<SortLiftsScreen> createState() => _SortLiftsScreenState();
}

class _SortLiftsScreenState extends State<SortLiftsScreen> {
  bool _busy = false;
  String? _note;
  bool _noteIsError = false;

  /// The lifts it may be, likeliest first: the same measure, a word of
  /// the name in common (not its equipment's), the same equipment before
  /// another.
  static List<CatalogExercise> _maybe(CatalogExercise lift) {
    final own = _words(lift.name);
    final scored = <(double, CatalogExercise)>[];
    for (final e in exerciseCatalog) {
      if (e.unsorted || e.key == lift.key || !_sameMeasure(e, lift)) continue;
      final shared = _words(e.name).where(own.contains).length;
      if (shared == 0) continue;
      scored.add((shared + (e.equipment == lift.equipment ? 0.5 : 0), e));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final (_, e) in scored.take(3)) e];
  }

  /// A name's words that say what the lift is: not its equipment, which
  /// the other app puts in brackets.
  static Set<String> _words(String name) => {
    for (final w
        in name
            .toLowerCase()
            .replaceAll(RegExp(r'\(.*?\)'), ' ')
            .split(RegExp(r'[^a-z0-9]+')))
      if (w.length > 2 && !_equipmentWords.contains(w)) w,
  };

  static const _equipmentWords = {
    'barbell',
    'dumbbell',
    'dumbbells',
    'machine',
    'cable',
    'band',
    'smith',
    'kettlebell',
    'bodyweight',
    'the',
    'and',
    'with',
  };

  /// Unspecified is reps, so equal measures are equal values.
  static bool _sameMeasure(CatalogExercise a, CatalogExercise b) =>
      a.measure == b.measure;

  Future<void> _sort(CatalogExercise lift, String into) async {
    final c = copy.sortLifts;
    final provider = context.read<WorkoutProvider>();
    if (into.isNotEmpty) {
      final target = exerciseName(into);
      final sure = await confirmDialog(
        context,
        title: c.confirmTitle.replaceAll('{lift}', target),
        body: c.confirmBody
            .replaceAll('{name}', lift.name)
            .replaceAll('{lift}', target),
        confirm: c.confirm,
        cancel: c.cancel,
      );
      if (!sure || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      final moved = await provider.sortExercise(lift.key, into);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _noteIsError = false;
        _note = into.isEmpty
            ? null
            : c.moved
                  .replaceAll('{n}', '$moved')
                  .replaceAll('{lift}', exerciseName(into));
      });
      // Kept: what it trains was a guess from its name.
      if (into.isEmpty && mounted) {
        await editExercise(context, exerciseKey: lift.key);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _noteIsError = true;
        _note = c.failed.replaceAll('{error}', _plain(e));
      });
    }
  }

  /// An error's message without the platform's wrapping.
  static String _plain(Object e) {
    final text = '$e';
    final at = text.indexOf('InvalidArgument(');
    if (at < 0) return text;
    return text.substring(at + 16).replaceAll(RegExp(r'"?\)*$'), '');
  }

  Future<void> _choose(CatalogExercise lift) async {
    final c = copy.sortLifts;
    final maybe = _maybe(lift);
    final into = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        // Scrolls on a short screen rather than hiding its last choices.
        child: SheetScroll(
          top: SheetTop(title: lift.name),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final m in maybe)
                FlatRow(
                  label: m.name,
                  subtitle: c.maybeHeading,
                  onTap: () => Navigator.pop(context, m.key),
                ),
              FlatRow(
                label: c.isMine,
                onTap: () async {
                  final key = await pickLift(
                    context,
                    where: (e) =>
                        !e.unsorted &&
                        e.key != lift.key &&
                        _sameMeasure(e, lift),
                  );
                  if (key != null && context.mounted) {
                    Navigator.pop(context, key);
                  }
                },
              ),
              FlatRow(
                label: c.keep,
                subtitle: c.keepSub,
                onTap: () => Navigator.pop(context, ''),
              ),
            ],
          ),
        ),
      ),
    );
    if (into != null && mounted) await _sort(lift, into);
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilt whenever the account changes: an AI may sort them meanwhile.
    context.watch<WorkoutProvider>();
    final c = copy.sortLifts;
    final t = context.tokens;
    final waiting = unsortedLifts;
    final done = widget.done;
    final note = _note;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (done != null) _Line(done),
          if (note != null) _Line(note, error: _noteIsError),
          if (waiting.isEmpty)
            _Line(c.none)
          else ...[
            _Line(c.intro.replaceAll('{n}', '${waiting.length}')),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Text(
                c.aiHint,
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ),
            for (final lift in waiting)
              FlatRow(
                label: lift.name,
                subtitle: [
                  if (lift.muscles.isNotEmpty)
                    c.guessed.replaceAll(
                      '{muscles}',
                      lift.muscles.map(muscleName).join(', '),
                    ),
                  for (final m in _maybe(lift)) '${c.maybeHeading}: ${m.name}',
                ].join('\n'),
                onTap: _busy ? null : () => _choose(lift),
              ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final String text;
  final bool error;

  const _Line(this.text, {this.error = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Text(
        text,
        style: TextStyle(
          fontSize: t.size.body,
          color: error ? Theme.of(context).colorScheme.error : t.text,
          height: 1.35,
        ),
      ),
    );
  }
}
