/// A change someone (or an assistant) sent, waiting for a yes: what kind it
/// is, who it's from, a row for each thing it changes, and Deny or Accept.
/// The same card wherever one is shown (the bar mid-workout, the page Home
/// opens, the programme, setup) and whoever sent it: only the From line
/// differs. One that can't be made any more says why, and is dismissed.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../gen/workout/v1/workout.pb.dart';
import '../logic/change_rows.dart';
import '../logic/exercises.dart' show MuscleCatalog;
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/toast.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'exercise_info.dart' show showProposedExercise;
import 'figure.dart';
import 'user_square.dart';

/// Who sent [change], as its From line names them: "Sam", "Sam's Claude",
/// or, for an assistant of the person's own ([mine]), "your Claude".
String senderName(Change change, User? user, {required bool mine}) {
  final c = copy.changes;
  if (mine) return c.senderYours.replaceAll('{via}', change.via);
  final name = user?.name ?? change.fromName;
  return change.via.isEmpty
      ? name
      : c.senderVia.replaceAll('{name}', name).replaceAll('{via}', change.via);
}

class ChangeCard extends StatefulWidget {
  final Change change;

  /// The sender, when they're a gym bro: their name and square.
  final User? user;

  /// Answers it; says why when it doesn't apply.
  final Future<String?> Function(List<Change> changes, bool accept) onAnswer;

  /// The rows' tallest, more of them scrolling; as tall as they are when
  /// null.
  final double? rowsMaxHeight;

  const ChangeCard({
    super.key,
    required this.change,
    required this.onAnswer,
    this.user,
    this.rowsMaxHeight,
  });

  @override
  State<ChangeCard> createState() => _ChangeCardState();
}

class _ChangeCardState extends State<ChangeCard> {
  bool _busy = false;

  Future<void> _answer(bool accept) async {
    // A second tap before the buttons are drawn disabled.
    if (_busy) return;
    setState(() => _busy = true);
    String? problem;
    try {
      problem = await widget.onAnswer([widget.change], accept);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // Said even with the card gone: one that no longer applies goes as it
    // is answered.
    if (problem != null) {
      showToast(msg: problem);
    } else if (MuscleCatalog.small) {
      showToast(msg: answeredText(widget.change, accept));
    }
  }

  /// A button's word, whole on its one line however large the phone's text.
  Widget _label(String text) =>
      FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final change = widget.change;
    final stale = change.problem.isNotEmpty;
    final mine = context.read<WorkoutProvider>().isMine(change);
    final text = TextStyle(
      fontSize: t.size.bodyLg,
      color: stale ? t.muted : t.text,
    );
    final muted = text.copyWith(color: t.muted);
    final rule = Divider(height: 1, thickness: 1, color: t.hairline);
    final rows = ChangeRows(change, muted: stale);
    // In the workout bar of a small phone or with large text, what is over
    // the rows scrolls with them: else the card is taller than the screen.
    final tall = MediaQuery.sizeOf(context).height;
    final large = largeText(context);
    final tight = widget.rowsMaxHeight != null && (large || tall < 700);
    final head = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(
            changeHeading(change),
            style: text.copyWith(fontWeight: t.weight.bold),
          ),
          Row(
            children: [
              Flexible(
                child: Text(
                  c.from.replaceAll(
                    '{who}',
                    senderName(change, widget.user, mine: mine),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: muted,
                ),
              ),
              if (widget.user case final user?)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: UserSquare(
                    user: user,
                    size: 22,
                    emojiSize: t.size.small,
                  ),
                ),
            ],
          ),
          if (changeNote(change) case final note when note.isNotEmpty)
            Text(note, style: text),
          if (changeCaution(change) case final caution when caution.isNotEmpty)
            Text(caution, style: muted),
        ],
      ),
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: t.panel,
        borderRadius: t.brSm,
        border: Border.all(color: t.outline),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!tight) head,
          if (!tight) rule,
          // Not in the workout bar, where the buttons matter more.
          if (widget.rowsMaxHeight == null) ?_figure(change, rule),
          if (widget.rowsMaxHeight case final tallest?)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: tight
                    ? math.min(tallest, tall * (large ? 0.28 : 0.36))
                    : tallest,
              ),
              child: _Scrolls(
                child: tight
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [head, rule, rows],
                      )
                    : rows,
              ),
            )
          else
            rows,
          if (acceptNote(change) case final note when note.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Text(note, style: muted),
            ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => _answer(false),
                      child: _label(stale ? c.dismiss : c.deny),
                    ),
                  ),
                ),
                if (!stale)
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        onPressed: _busy ? null : () => _answer(true),
                        child: _label(c.accept),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the one exercise or muscle group [change] is about works, front and
/// back, over [rule]; null for anything else.
Widget? _figure(Change change, Widget rule) {
  if (change.steps.length != 1) return null;
  final step = change.steps.single;
  final effect = step.exerciseEffect;
  final group = onlyGroup(step);
  if (!effect.hasAfter() && group == null) return null;
  // Where it can't be drawn the rows under it name the muscles.
  return FigureOr(
    figure: (failed) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 136,
          padding: const EdgeInsets.symmetric(vertical: 8),
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: effect.hasAfter()
                ? BothSides(
                    shares: {
                      for (final w in effect.after.trains) w.muscle: w.sets,
                    },
                    onFailed: failed,
                  )
                : BothSides(focus: {...group!.muscles}, onFailed: failed),
          ),
        ),
        rule,
      ],
    ),
  );
}

/// What a change does, a row for each thing, under its headings.
class ChangeRows extends StatelessWidget {
  final Change change;

  /// It can't be made any more.
  final bool muted;

  const ChangeRows(this.change, {super.key, this.muted = false});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.select<SettingsProvider, WeightUnit>(
      (s) => s.weightUnit,
    );
    final text = TextStyle(
      fontSize: t.size.bodyLg,
      color: muted ? t.muted : t.text,
    );
    final rule = Divider(height: 1, thickness: 1, color: t.hairline);
    final exercises = [
      for (final s in change.steps)
        if (s.hasExerciseEffect()) s.exerciseEffect,
    ];
    final all = [
      for (final s in change.steps)
        if (s.kind == 'muscle_groups') ...groupRows(s),
      ...changeRows(change, unit),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final effect in exercises) ...[
          _ExerciseName(effect, text),
          rule,
          // Of many, their names: each opens.
          if (exercises.length <= 6)
            for (final row in exerciseRows(effect)) ...[
              _ChangeRow(row, text),
              rule,
            ],
        ],
        for (final (i, row) in all.indexed) ...[
          if (row.heading.isNotEmpty &&
              (i == 0 || all[i - 1].heading != row.heading)) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
              child: Semantics(
                header: true,
                child: Text(
                  row.heading,
                  style: text.copyWith(
                    fontWeight: t.weight.bold,
                    color: muted ? t.muted : t.text,
                  ),
                ),
              ),
            ),
            rule,
          ],
          _ChangeRow(row, text),
          rule,
        ],
      ],
    );
  }
}

/// An exercise a change makes, changes or takes away, over what becomes of
/// it: a tap opens its page as it would be.
class _ExerciseName extends StatelessWidget {
  final ExerciseEffect effect;
  final TextStyle style;

  const _ExerciseName(this.effect, this.style);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.changes;
    final (name, what) = !effect.hasAfter()
        ? (effect.before.name, c.exerciseRemoved)
        : effect.hasBefore()
        ? (effect.after.name, c.exerciseChanged)
        : (effect.after.name, c.exerciseNew);
    final [before, between, after] = c.thing.split(RegExp(r'\{\w+\}'));
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: effect.hasAfter()
            ? () => showProposedExercise(context, effect.after)
            : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: before,
                    children: [
                      TextSpan(
                        text: name,
                        // Orange: it opens.
                        style: effect.hasAfter() && style.color != t.muted
                            ? TextStyle(color: t.primaryText)
                            : null,
                      ),
                      TextSpan(text: '$between$what$after'),
                    ],
                  ),
                  style: style.copyWith(fontWeight: t.weight.bold),
                ),
              ),
              if (effect.hasAfter())
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(AppIcons.forward, size: 18, color: t.muted),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One thing it changes, as a row of its own: the thing on the left and
/// what becomes of it on the right, a line each.
class _ChangeRow extends StatelessWidget {
  final ChangeRow row;
  final TextStyle style;

  const _ChangeRow(this.row, this.style);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
              child: Text(
                row.about,
                style: style.copyWith(fontWeight: t.weight.bold),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final one in row.what)
                    Text.rich(
                      t.figuresIn(one, style),
                      textAlign: TextAlign.end,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Rows that may be taller than their room: a bar says there are more.
class _Scrolls extends StatefulWidget {
  final Widget child;

  const _Scrolls({required this.child});

  @override
  State<_Scrolls> createState() => _ScrollsState();
}

class _ScrollsState extends State<_Scrolls> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scrollbar(
    controller: _controller,
    thumbVisibility: true,
    child: SingleChildScrollView(controller: _controller, child: widget.child),
  );
}
