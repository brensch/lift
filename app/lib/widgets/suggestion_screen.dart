/// A suggestion laid out to decide on, as one change to the program, on a
/// page of its own: who and why, the week before and after, how each lift's
/// progression moves, and the other numbers it changes; then use it or not, pinned at the bottom. Home's
/// pending row and the Program screen open it.
library;

import '../logic/say_error.dart';
import '../logic/session_state.dart' show formatRestClock;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/workout.pb.dart';
import '../logic/busy.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/app_logger.dart';
import '../services/toast.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// Opens [suggestion] as a page of its own over the current one: what
/// it changes worked out first (on this phone, by the core), so the page
/// opens whole.
Future<void> openSuggestion(BuildContext context, Suggestion suggestion) async {
  final provider = context.read<WorkoutProvider>();
  final shown = await Busy.during(provider.explainSuggestion(suggestion.id));
  if (!context.mounted) return;
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      settings: const RouteSettings(name: '/suggestion'),
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: SuggestionScreen(suggestion: suggestion, shown: shown),
      ),
    ),
  );
}

/// A progression in a sentence: "5 reps a set; hit them all and it adds
/// 5 lb", then its deload and its scheme when it has them.
String ruleText(RuleSummary r, WeightUnit unit) {
  final c = copy.suggestions;
  final step = r.incrementLb > 0
      ? formatWeight(r.incrementLb, unit, includeUnit: true)
      : c.ruleStepDefault;
  final main = switch (r.kind) {
    'fixed' =>
      c.ruleFixed
          .replaceAll('{sets}', '${r.sets}')
          .replaceAll('{reps}', '${r.reps}')
          .replaceAll(
            '{weight}',
            formatWeight(r.weightLb, unit, includeUnit: true),
          ),
    'linear' =>
      c.ruleLinear.replaceAll('{reps}', '${r.reps}').replaceAll('{step}', step),
    'double' =>
      c.ruleDouble
          .replaceAll('{low}', '${r.repLow}')
          .replaceAll('{high}', '${r.repHigh}')
          .replaceAll('{step}', step),
    'percent_of_max' =>
      c.rulePercentOfMax
          .replaceAll('{sets}', '${r.sets}')
          .replaceAll('{reps}', '${r.reps}')
          .replaceAll('{percent}', '${(r.fraction * 100).round()}%'),
    'cycle' => c.ruleCycle.replaceAll('{n}', '${r.cycleSteps}'),
    'formula' => r.note.isNotEmpty ? r.note : c.ruleFormula,
    _ => c.ruleEstimatedMax,
  };
  return [
    main,
    if (r.kind == 'linear' && r.deloadAfterFails > 0)
      c.ruleDeload
          .replaceAll('{n}', '${r.deloadAfterFails}')
          .replaceAll('{pct}', '${(r.deloadFactor * 100).round()}'),
    if (r.scheme.isNotEmpty && r.scheme != 'straight')
      c.ruleScheme.replaceAll('{scheme}', _words(r.scheme)),
  ].join('. ');
}

/// A key or path as words: "defaults.rest_seconds" → "Rest seconds".
String _words(String key) {
  final parts = key
      .replaceAll(RegExp(r'\[\d+\]'), '')
      .split('.')
      .where((p) => p != 'defaults' && p != 'settings' && p.isNotEmpty)
      .map((p) => p.replaceAll('_', ' '));
  final text = parts.join(' ');
  return text.isEmpty ? key : text[0].toUpperCase() + text.substring(1);
}

String _number(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(2);

/// A suggestion's explanation as the diff a sent change carries: the same
/// shape, drawn by [programDiffRows].
ProgramDiff diffOf(ExplainSuggestionResponse shown) => ProgramDiff(
  rotationBefore: shown.rotationBefore,
  rotationAfter: shown.rotationAfter,
  workouts: shown.workouts,
  lifts: shown.lifts,
  numbers: shown.numbers,
);

/// What a programme change does, as rows under headings: the week before
/// and after, how each lift's progression moves, and the other numbers it
/// changes. The suggestion page and a waiting change's card draw it.
List<Widget> programDiffRows(
  BuildContext context,
  ProgramDiff diff,
  WeightUnit unit,
) {
  final c = copy.suggestions;
  final mono = context.tokens.mono(
    TextStyle(fontSize: context.tokens.size.body),
  );
  final week = <Widget>[];
  final before = diff.rotationBefore.join(' · ');
  final after = diff.rotationAfter.join(' · ');
  if (before != after) {
    week.add(FlatRow(label: after, subtitle: before));
  }
  for (final w in diff.workouts) {
    final line = switch (w.verb) {
      ChangeVerb.CHANGE_VERB_ADD => c.workoutAdded,
      ChangeVerb.CHANGE_VERB_REMOVE => c.workoutRemoved,
      _ => c.workoutChanged,
    };
    week.add(
      FlatRow(
        label: line.replaceAll('{name}', w.name),
        subtitle: w.exercises.isEmpty ? null : w.exercises.join(', '),
      ),
    );
  }
  return [
    if (week.isNotEmpty) ...[FlatHeading(c.weekHeading), ...week],
    if (diff.lifts.isNotEmpty) ...[
      FlatHeading(c.liftsHeading),
      for (final l in diff.lifts)
        FlatRow(
          label: l.name,
          subtitle: [
            // The rule when it moved (a rest alone says only the rest).
            if (!l.hasBefore()) ...[
              ruleText(l.after, unit),
              c.ruleNewLift,
            ] else if (ruleText(l.before, unit) != ruleText(l.after, unit)) ...[
              ruleText(l.after, unit),
              c.ruleWas.replaceAll('{rule}', ruleText(l.before, unit)),
            ],
            if (l.hasBefore() && l.before.restSeconds != l.after.restSeconds)
              c.ruleRest
                  .replaceAll('{before}', formatRestClock(l.before.restSeconds))
                  .replaceAll('{after}', formatRestClock(l.after.restSeconds)),
          ].join('\n'),
        ),
    ],
    if (diff.numbers.isNotEmpty) ...[
      FlatHeading(c.alsoHeading),
      for (final n in diff.numbers)
        FlatRow(
          label: _words(n.path),
          trailing: Text(
            c.numberLine
                .replaceAll('{before}', _number(n.before))
                .replaceAll('{after}', _number(n.after)),
            style: mono,
          ),
        ),
    ],
  ];
}

class SuggestionScreen extends StatefulWidget {
  final Suggestion suggestion;

  /// What it changes, as read before opening; null if that failed, and
  /// the page reads it itself.
  final ExplainSuggestionResponse? shown;

  const SuggestionScreen({super.key, required this.suggestion, this.shown});

  @override
  State<SuggestionScreen> createState() => _SuggestionScreenState();
}

class _SuggestionScreenState extends State<SuggestionScreen> {
  late ExplainSuggestionResponse? _shown = widget.shown;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    if (_shown != null) return;
    context
        .read<WorkoutProvider>()
        .explainSuggestion(widget.suggestion.id)
        .then((shown) {
          if (mounted) setState(() => _shown = shown);
        });
  }

  Future<void> _answer(bool accept) async {
    setState(() => _busy = true);
    String? problem;
    try {
      problem = await context.read<WorkoutProvider>().answerSuggestion(
        widget.suggestion.id,
        accept,
      );
    } catch (e) {
      // Said, never swallowed: the buttons come back to try again.
      AppLogger.instance.warn('Suggestion', 'answer failed', {
        'error': '$e',
        'accept': accept,
      });
      problem = copy.suggestions.answerFailed.replaceAll(
        '{error}',
        sayError(e),
      );
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (problem != null) {
      showToast(msg: problem);
      return;
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.suggestions;
    final s = widget.suggestion;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final waiting = s.status == SuggestionStatus.SUGGESTION_STATUS_UNSPECIFIED;
    final fits = s.problem.isEmpty;
    final shown = _shown;
    final muted = TextStyle(fontSize: t.size.body, color: t.muted);

    return Scaffold(
      appBar: AppBar(title: PageTitle(c.heading)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Text(
              s.title,
              style: TextStyle(
                fontSize: t.size.titleLg,
                fontWeight: t.weight.heavy,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(c.from.replaceAll('{name}', s.fromName), style: muted),
          ),
          if (s.note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
              child: Text(s.note, style: TextStyle(fontSize: t.size.body)),
            ),
          const SizedBox(height: 8),
          if (shown == null && fits)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (shown != null) ...programDiffRows(context, diffOf(shown), unit),
          if (waiting && !fits)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                c.noLongerFits.replaceAll('{problem}', s.problem),
                style: muted,
              ),
            ),
          if (!waiting)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                s.status == SuggestionStatus.SUGGESTION_STATUS_ACCEPTED
                    ? c.accepted
                    : c.declined,
                style: muted,
              ),
            ),
        ],
      ),
      // The answer stays in reach however long the change is.
      bottomNavigationBar: !waiting
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (fits)
                      SizedBox(
                        height: 52,
                        child: FilledButton(
                          onPressed: _busy ? null : () => _answer(true),
                          child: Text(c.accept),
                        ),
                      ),
                    TextButton(
                      onPressed: _busy ? null : () => _answer(false),
                      child: Text(c.decline),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
