/// One exercise of the live workout, full width: its name, what it's set
/// to (weight × reps) with a pencil for the weight page and a grip to drag
/// it to a new place in the order, then its sets as circles in two rows —
/// the warmups, then the working sets — each labelled down its left edge.
/// A superset or circuit is one section: its lifts' names stacked, each
/// with its own weight and pencil, then one row of their sets in the order
/// they're done (a round, a gap, the next round), each circle with its
/// lift's short code under it. It drags as one.
/// A finished exercise folds to its header alone (its name, a tick after
/// it, what it was done at), so the ones still to do have the screen; a tap
/// on it unfolds the circles again. Folding and unfolding slide: the
/// circles draw up under the header and back down from it.
library;

import 'note_page.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../widgets/past_notes.dart';
import '../../widgets/common/marquee_text.dart';
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../gen/workout/v1/wearable.pb.dart' show QuickAnswer;
import '../../logic/exercise_blocks.dart';
import '../../logic/exercises.dart';
import '../../logic/how_it_went.dart';
import '../../theme/app_icons.dart';
import '../../providers/settings_provider.dart';
import '../../logic/set_labels.dart';
import '../../theme/theme_spec.dart';
import '../../tutorial/sandbox_pages.dart';
import '../../tutorial/tutorial_target.dart';
import 'section_workout.dart';
import 'live_set_circle.dart';
import 'set_circle.dart';
import '../../widgets/lift_guide.dart';

const double _padding = 16;
const double _circleGap = 8;
// Room around the circles for the lifting glow.
const double _glow = 6;

class ExerciseSection extends StatefulWidget {
  /// Its lift, or a group's lifts in order.
  final List<ExerciseBlock> blocks;

  /// The workout it belongs to: yours (tappable) or a partner's.
  final SectionWorkout workout;

  /// The exercise the next set belongs to: drawn on the panel colour.
  final bool focused;

  /// Every set of it is done.
  final bool finished;

  /// Set for a section that can be dragged to a new place in the order.
  final int? dragIndex;

  /// Opens a lift's weight page (change the weight, or remove it).
  final void Function(ExerciseBlock block)? onEdit;

  /// A line about the set in hand, under the name: on the exercise in focus.
  final Widget? note;

  /// Its last set was done a moment ago: it starts open and folds away, so
  /// finishing an exercise is seen to put it away rather than swap it.
  final bool justFinished;

  const ExerciseSection({
    super.key,
    required this.blocks,
    required this.workout,
    required this.focused,
    required this.finished,
    this.dragIndex,
    this.onEdit,
    this.note,
    this.justFinished = false,
  });

  @override
  State<ExerciseSection> createState() => _ExerciseSectionState();
}

class _ExerciseSectionState extends State<ExerciseSection> {
  /// A finished exercise unfolded to its circles again.
  bool _unfolded = false;

  /// The finished lifts whose answer is being given again, from their
  /// line.
  final _answering = <String>{};

  @override
  void initState() {
    super.initState();
    if (widget.finished && widget.justFinished) {
      _unfolded = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _unfolded = false);
      });
    }
  }

  ExerciseBlock get block => widget.blocks.first;
  bool get grouped => widget.blocks.length > 1;
  SectionWorkout get workout => widget.workout;
  bool get focused => widget.focused;
  bool get finished => widget.finished;
  int? get dragIndex => widget.dragIndex;
  VoidCallback? editOf(ExerciseBlock b) =>
      widget.onEdit == null ? null : () => widget.onEdit!(b);

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final w = workout;
    final wp = w.actions;
    final live = wp != null;
    final sets = [
      for (final b in widget.blocks) ...b.sets.where((s) => !s.cancelled),
    ]..sort((a, b) => a.workoutOrder.compareTo(b.workoutOrder));
    final warmups = sets.where((s) => s.warmup).toList();
    // The main sets (plain, top, back-off, ramp) make the Working row and
    // what the header says; as many as you can, drops and minis get rows
    // of their own. A
    // group's are one row, in the order they're done.
    final working = sets
        .where((s) => !s.warmup && (grouped || !isPartial(s)))
        .toList();
    final drops = grouped
        ? const <ProposedSet>[]
        : sets
              .where((s) => !s.warmup && s.role == SetRole.SET_ROLE_DROP)
              .toList();
    final minis = grouped
        ? const <ProposedSet>[]
        : sets
              .where((s) => !s.warmup && s.role == SetRole.SET_ROLE_MINI)
              .toList();
    final codes = liftCodes([
      for (final b in widget.blocks) exerciseName(b.exercise),
    ]);
    String codeOf(ProposedSet set) => codes[exerciseName(set.exercise)] ?? '';
    // The warmup "Skip" skips: the next one still to do.
    final openWarmup = warmups
        .where((s) => !w.isDone(s.id) && !w.isPassedWarmup(s))
        .firstOrNull;

    final nextId = w.nextSetId;
    final liftingId = w.liftingSetId;
    // The just-done set waiting on its Easy/Perfect/Hard answer: when it's one of
    // this exercise's, its row carries the inline answer buttons.
    final askingId = w.questionSetId;

    Widget circle(ProposedSet set) => TutorialTarget(
      id: 'workout_set_${set.id}',
      radius: const BorderRadius.all(Radius.circular(SetCircle.diameter)),
      grow: 4,
      child: LiveSetCircle(
        key: ValueKey('set-circle-${set.id}'),
        workout: w,
        set: set,
      ),
    );

    // The set a row follows: the one being lifted or up next, if it is in
    // that row.
    String? followIn(List<ProposedSet> row) {
      for (final id in [liftingId, nextId]) {
        if (id != null && row.any((s) => s.id == id)) return id;
      }
      return null;
    }

    // What a lift is set to now: its next working set still to do (or the
    // last, once all are done); mid-ramp, the rung.
    final unit = context.watch<SettingsProvider>().weightUnit;
    List<ProposedSet> mainOf(ExerciseBlock b) => sets
        .where((s) => s.exercise == b.exercise && !s.warmup && !isPartial(s))
        .toList();
    ProposedSet? targetOf(ExerciseBlock b) {
      final main = mainOf(b);
      return main.where((s) => !w.isDone(s.id)).firstOrNull ?? main.lastOrNull;
    }

    final targets = {for (final b in widget.blocks) b.exercise: targetOf(b)};

    // Under a circle, small: in a group its lift's code; then its weight
    // (a back-off, a drop, a pyramid step),
    // where it isn't the header's.
    String? caption(ProposedSet set) {
      final under = circleCaption(set, targets[set.exercise], unit);
      final parts = [if (grouped) codeOf(set), ?under];
      return parts.isEmpty ? null : parts.join(' ');
    }

    // A group's rounds: a little more room before each new one.
    bool newRound(List<ProposedSet> row, int i) =>
        grouped &&
        i > 0 &&
        row[i].exercise == block.exercise &&
        row[i - 1].exercise != block.exercise;

    // A row's circles, captioned when any of them needs one, so a row's
    // circles stay level.
    List<Widget> captioned(List<ProposedSet> row) {
      final captions = [for (final s in row) caption(s)];
      if (captions.every((c) => c == null)) {
        return [for (final s in row) circle(s)];
      }
      return [
        for (var i = 0; i < row.length; i++)
          Container(
            width: SetCircle.diameter + (newRound(row, i) ? _circleGap : 0),
            alignment: Alignment.centerRight,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                circle(row[i]),
                const SizedBox(height: 2),
                SizedBox(
                  height: t.size.caption * 1.3,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: TutorialTarget(
                      id: 'workout_caption_${row[i].id}',
                      child: Text(
                        captions[i] ?? '',
                        maxLines: 1,
                        style: t.mono(
                          TextStyle(fontSize: t.size.caption, color: t.muted),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ];
    }

    // The set in hand, steady through a set's whole round: the one being
    // lifted, else the one just done while it is held (its countdown or
    // question, when nothing is up next), else the one up next.
    final mine = {for (final s in sets) s.id};
    final held = wp?.askingSetId ?? '';
    final handId = [
      liftingId,
      held,
      nextId ?? '',
    ].where((id) => id.isNotEmpty && mine.contains(id)).firstOrNull;
    // At the end of its row, on the lift in hand: skip (only when the set
    // in hand is a warmup), then note. A note is about the set lifted or just done, else the
    // last done on this lift, else the one up next.
    final tools = <String, Widget>{};
    if (wp != null && handId != null && widget.focused && !finished) {
      final done = sets.where((s) => w.isDone(s.id)).lastOrNull;
      final about = handId == liftingId || handId == held
          ? handId
          : (done?.id ?? handId);
      // Somewhere to open its page: the router, or the tutorial's own pages.
      final canNote =
          SandboxPages.maybeOf(context) != null ||
          GoRouter.maybeOf(context) != null;
      tools[handId] = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (openWarmup != null && warmups.any((s) => s.id == handId))
            _ToolIcon(
              icon: AppIcons.skip,
              tooltip: copy.workout.skipWarmups,
              onTap: () => wp.skipWarmup(openWarmup),
            ),
          if (canNote)
            TutorialTarget(
              id: 'workout_note',
              radius: t.brMd,
              child: _ToolIcon(
                icon: AppIcons.note,
                tooltip: copy.workoutNotes.button,
                // A draft left on that set opens to be finished, not a
                // blank page beside it.
                onTap: () => openNotePage(context, (
                  setId: about,
                  note: wp.workout?.notes
                      .where((n) => n.draft && n.setId == about)
                      .lastOrNull,
                  fromLog: false,
                )),
              ),
            ),
        ],
      );
    }

    // A ramp set's question is about that set: its answers are after it, in
    // its row. A lift's are at the foot of its section, under the circles,
    // so what was just tapped doesn't move.
    final asksLift = wp != null && wp.asksLift;
    Widget? answersIn(List<ProposedSet> row) =>
        wp != null &&
            !asksLift &&
            askingId.isNotEmpty &&
            row.any((s) => s.id == askingId)
        ? _AnswerButtons(onAnswer: (a) => wp.answerQuick(askingId, a))
        : null;

    // Under a finished lift's name: what it's given next time, and the
    // answer that made it so. A tap brings the three answers back.
    Widget? nextTimeOf(ExerciseBlock m) {
      final next = wp?.nextTimeFor(m.exercise);
      if (wp == null || next == null) return null;
      // Still being asked, at the section's foot.
      if (asksLift && m.sets.any((s) => s.id == askingId)) return null;
      return Padding(
        padding: const EdgeInsets.fromLTRB(_padding, 0, _padding, 4),
        child: next.asks && _answering.contains(m.exercise)
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _AnswerButtons(
                  onAnswer: (a) {
                    setState(() => _answering.remove(m.exercise));
                    wp.answerLift(m.exercise, switch (a) {
                      QuickAnswer.QUICK_ANSWER_EASY =>
                        LiftAnswer.LIFT_ANSWER_EASY,
                      QuickAnswer.QUICK_ANSWER_PERFECT =>
                        LiftAnswer.LIFT_ANSWER_PERFECT,
                      _ => LiftAnswer.LIFT_ANSWER_HARD,
                    });
                  },
                ),
              )
            : NextTimeLine(
                next: next,
                measure:
                    targets[m.exercise]?.measure ?? Measure.MEASURE_UNSPECIFIED,
                onTap: next.asks
                    ? () => setState(() => _answering.add(m.exercise))
                    : null,
              ),
      );
    }

    final folded = finished && !_unfolded;
    void toggle() => setState(() => _unfolded = !_unfolded);
    // The header's buttons, small enough that a folded exercise is one line.
    const tight = BoxConstraints(minWidth: 32, minHeight: 28);

    // The header, the same folded or open: the name (a finished one with a
    // tick after it), the pencil for the weight page, what it's set to.
    // Tapping the name edits a live exercise and folds a finished one.
    // A group has one per lift; the first has the fold and the grip.
    Widget headerFor(ExerciseBlock m, {required bool first}) {
      final onEdit = editOf(m);
      final targetSet = targets[m.exercise];
      // With a grip, the right margin is the grip's: its touch area runs
      // to the screen's edge.
      return Padding(
        padding: EdgeInsets.only(
          left: _padding,
          right: dragIndex == null ? _padding : 0,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 28),
          child: Row(
            children: [
              // The name takes the room it needs before the target does.
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: finished ? toggle : onEdit,
                  child: Row(
                    children: [
                      Flexible(
                        // Too long for the row: the lift in hand scrolls
                        // through its name now and then.
                        child: TutorialTarget(
                          id: 'workout_name_${m.exercise}',
                          child: MarqueeText(
                            exerciseName(m.exercise),
                            active: widget.focused && !finished,
                            style: TextStyle(
                              fontSize: t.size.subtitle,
                              fontWeight: t.weight.bold,
                              color: finished ? t.muted : t.text,
                            ),
                          ),
                        ),
                      ),
                      if (finished) ...[
                        const SizedBox(width: 8),
                        Icon(
                          AppIcons.check,
                          size: t.size.subtitle,
                          color: t.muted,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              // The lift's info page, then the pencil, then the target
              // flush with the right margin.
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!folded && hasLiftInfo(m.exercise))
                    TutorialTarget(
                      id: 'workout_info_${m.exercise}',
                      child: IconButton(
                        key: Key('lift-info-${m.exercise}'),
                        tooltip: copy.liftInfo.open,
                        onPressed: () => showLiftInfo(context, m.exercise),
                        padding: EdgeInsets.zero,
                        constraints: tight,
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          AppIcons.info,
                          size: t.size.title,
                          color: t.muted,
                        ),
                      ),
                    ),
                  if (live && onEdit != null && !folded)
                    TutorialTarget(
                      id: 'workout_pencil_${m.exercise}',
                      child: IconButton(
                        tooltip: copy.workoutPage.weightAndReps,
                        onPressed: onEdit,
                        padding: EdgeInsets.zero,
                        constraints: tight,
                        // No 48px tap box around it: that is what made the row tall.
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        icon: Icon(
                          AppIcons.edit,
                          size: t.size.title,
                          color: t.muted,
                        ),
                      ),
                    ),
                ],
              ),
              if (targetSet != null)
                Text(
                  finished
                      ? doneText([
                          for (final s in sets)
                            if (s.exercise == m.exercise && !s.warmup)
                              if (w.doneFor(s.id) case final done?) (s, done),
                        ], unit)
                      : setTextFor(targetSet, unit),
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: finished ? t.muted : t.text,
                    ),
                  ),
                ),
              // Finished: fold it away, or bring its circles back. A
              // group's later lifts keep the room it takes (and the
              // grip's), so their targets line up under the first's.
              if (finished)
                Visibility.maintain(
                  visible: first,
                  child: IconButton(
                    onPressed: toggle,
                    padding: EdgeInsets.zero,
                    constraints: tight,
                    // No 48px tap box around it: that is what made the row tall.
                    style: IconButton.styleFrom(
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: Icon(
                      folded ? AppIcons.expandDown : AppIcons.expandUp,
                      size: t.size.title,
                      color: t.muted,
                    ),
                  ),
                ),
              // The grip: drags the exercise straight away. Its touch area
              // is the gap before it, the margin after it and the row's
              // height, all of it a hit (not only the icon's pixels); the
              // row lays out as it did.
              if (dragIndex != null)
                Visibility.maintain(
                  visible: first,
                  child: ReorderableDragStartListener(
                    index: dragIndex!,
                    enabled: first,
                    child: Listener(
                      behavior: HitTestBehavior.opaque,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 0, _padding, 0),
                        child: SizedBox(
                          height: 28,
                          child: TutorialTarget(
                            id: first ? 'workout_grip_$dragIndex' : '',
                            child: Icon(
                              AppIcons.drag,
                              size: t.size.title,
                              color: t.muted,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final content = Padding(
      padding: const EdgeInsets.fromLTRB(0, 2, 0, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, m) in widget.blocks.indexed) ...[
            headerFor(m, first: i == 0),
            ?nextTimeOf(m),
            // The programme's word on how to do it, while it's in hand.
            if (wp?.logFor(m.exercise)?.decision.hint case final hint?
                when hint.isNotEmpty)
              _Reveal(
                open: widget.focused && !finished,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(_padding, 0, _padding, 4),
                  child: TutorialTarget(
                    id: 'workout_hint',
                    child: Text(
                      hint,
                      style: TextStyle(
                        fontSize: t.size.body,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                  ),
                ),
              ),
          ],
          // The lift in hand's words: why it has its numbers, then what
          // you wrote about it before. They slide in once it becomes the
          // lift in hand (dropped at the top, say) and out of the one that
          // stops being it, never snapping the rows under them.
          _Reveal(
            open: wp != null && widget.focused && !finished,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (widget.note != null) widget.note!,
                if (wp != null)
                  for (final m in widget.blocks)
                    PastNotes(
                      notes: wp.pastNotesFor(m.exercise),
                      inset: _padding,
                    ),
              ],
            ),
          ),
          // The circles. A finished exercise's step back so the one in hand
          // stands out, and fold away: they draw up under the header as it
          // closes and come back down from it as it opens.
          TweenAnimationBuilder<double>(
            tween: Tween(end: folded ? 0 : 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOut,
            // Gone from the tree once shut: nothing under a line to tap.
            builder: (context, open, child) => open == 0
                ? const SizedBox(width: double.infinity)
                : ClipRect(
                    child: Align(
                      alignment: Alignment.bottomLeft,
                      heightFactor: open,
                      child: child,
                    ),
                  ),
            child: Opacity(
              opacity: finished ? 0.45 : 1,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (warmups.isNotEmpty)
                    _CircleRow(
                      label: copy.workout.warmupLabel,
                      follow: followIn(warmups),
                      ids: [for (final s in warmups) s.id],
                      after: tools,
                      children: [for (final s in warmups) circle(s)],
                    ),
                  if (working.isNotEmpty)
                    _CircleRow(
                      label: grouped
                          ? (widget.blocks.length > 2
                                ? copy.workout.circuitLabel
                                : copy.workout.supersetLabel)
                          : copy.workout.workingLabel,
                      follow: followIn(working),
                      ids: [for (final s in working) s.id],
                      after: tools,
                      trailing: answersIn(working),
                      children: captioned(working),
                    ),
                  if (drops.isNotEmpty)
                    _CircleRow(
                      label: copy.workout.dropLabel,
                      follow: followIn(drops),
                      ids: [for (final s in drops) s.id],
                      after: tools,
                      children: captioned(drops),
                    ),
                  if (minis.isNotEmpty)
                    _CircleRow(
                      label: copy.workout.miniLabel,
                      follow: followIn(minis),
                      ids: [for (final s in minis) s.id],
                      after: tools,
                      children: captioned(minis),
                    ),
                  if (asksLift && sets.any((s) => s.id == askingId))
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        _padding + 10,
                        _glow,
                        _padding,
                        _glow,
                      ),
                      child: _AnswerButtons(
                        onAnswer: (a) => wp.answerQuick(askingId, a),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );

    return AnimatedContainer(
      duration: _Reveal.duration,
      curve: Curves.easeInOutCubic,
      color: focused ? t.panel : t.panel.withValues(alpha: 0),
      child: content,
    );
  }
}

/// One row of circles with its label written down its left edge. It
/// scrolls sideways when there are more than fit, and follows the set in
/// hand: that circle moves to the left so what's left is in view.
class _CircleRow extends StatefulWidget {
  final String label;
  final List<Widget> children;

  /// The set ids of [children], in order.
  final List<String> ids;

  /// The set to keep at the left, if it's in this row.
  final String? follow;

  /// After the circles: the Easy/Perfect/Hard answer.
  final Widget? trailing;

  /// At the end of the row, by the id of the set they belong to (one of
  /// its own, else none here): the set in hand's skip and note.
  final Map<String, Widget> after;

  const _CircleRow({
    required this.label,
    required this.children,
    required this.ids,
    this.follow,
    this.trailing,
    this.after = const {},
  });

  @override
  State<_CircleRow> createState() => _CircleRowState();
}

class _CircleRowState extends State<_CircleRow> {
  final _scroll = ScrollController();
  String? _followed;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _follow() {
    final id = widget.follow;
    if (id == null || id == _followed) return;
    _followed = id;
    final index = widget.ids.indexOf(id);
    if (index < 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        (index * (SetCircle.diameter + _circleGap)).clamp(
          0.0,
          _scroll.position.maxScrollExtent,
        ),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    _follow();
    return Row(
      children: [
        // The label down the left edge, as narrow as it gets.
        SizedBox(
          width: _padding + 6,
          child: Center(
            child: RotatedBox(
              quarterTurns: 3,
              child: Text(
                widget.label,
                maxLines: 1,
                // Smaller than a heading: it has a circle's height to fit in.
                style: t.label().copyWith(fontSize: t.size.caption),
              ),
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(4, _glow, _padding, _glow),
            // From the top: a circle with a caption under it is taller than
            // one without, and the answer buttons line up with the circles,
            // not with circle and caption together.
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < widget.children.length; i++) ...[
                  if (i > 0) const SizedBox(width: _circleGap),
                  widget.children[i],
                ],
                if (widget.trailing != null) ...[
                  const SizedBox(width: _circleGap + 4),
                  widget.trailing!,
                ],
                // The row's tools, last: those of any of its sets.
                for (final id in widget.ids)
                  if (widget.after[id] case final tool?) ...[
                    const SizedBox(width: _circleGap),
                    tool,
                  ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// [child] while [open], coming and going smoothly: it opens downward as
/// it fades in and settles from a little above; it closes the same way
/// back, on the same clock, so one closing as another opens match. Open from
/// the start, it is simply there: a page opens whole.
class _Reveal extends StatefulWidget {
  final bool open;
  final Widget child;

  static const duration = Duration(milliseconds: 420);

  const _Reveal({required this.open, required this.child});

  @override
  State<_Reveal> createState() => _RevealState();
}

class _RevealState extends State<_Reveal> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: _Reveal.duration,
    value: widget.open ? 1 : 0,
  );

  @override
  void didUpdateWidget(_Reveal old) {
    super.didUpdateWidget(old);
    if (widget.open == old.open) return;
    // In and out on the same clock: the words going out of one lift and
    // coming into the next start together and finish together.
    if (widget.open) {
      _c.forward();
    } else {
      _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic);
    // One curve both ways, so a fade out mirrors the fade in beside it.
    final fade = CurvedAnimation(parent: _c, curve: Curves.easeInOut);
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        if (_c.value == 0) return const SizedBox(width: double.infinity);
        return ClipRect(
          child: Align(
            alignment: Alignment.topLeft,
            heightFactor: size.value,
            child: Opacity(
              opacity: fade.value,
              child: Transform.translate(
                offset: Offset(0, -8 * (1 - fade.value)),
                child: child,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A bare icon at the end of the row in hand, a circle's height: skip,
/// note.
class _ToolIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _ToolIcon({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: SetCircle.diameter,
          child: Icon(icon, size: t.size.titleLg, color: t.muted),
        ),
      ),
    );
  }
}

/// A finished lift's line: "🍰 Next time: 160 lb × 5". With no answer it
/// asks for one, quietly, at its end.
class NextTimeLine extends StatelessWidget {
  final NextTime next;
  final Measure measure;

  /// Brings the three answers back; null when it doesn't ask.
  final VoidCallback? onTap;

  const NextTimeLine({
    super.key,
    required this.next,
    required this.measure,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final face = answerFace(next.answer);
    final style = TextStyle(
      fontSize: t.size.body,
      fontWeight: t.weight.medium,
      color: t.text,
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Text.rich(
          TextSpan(
            children: [
              if (face.isNotEmpty) TextSpan(text: '$face '),
              t.figuresIn(nextTimeText(next, unit, measure), style),
              if (face.isEmpty && onTap != null)
                TextSpan(
                  text: ' · ${copy.workout.quickQuestion}',
                  style: style.copyWith(color: t.muted),
                ),
            ],
          ),
          style: style,
        ),
      ),
    );
  }
}

/// Easy / Perfect / Hard, the same answer the banner offers in reach of what
/// it is about: at the end of the row of a ramp set that asks, under the
/// circles of a lift that does, or in place of a finished lift's line.
class _AnswerButtons extends StatelessWidget {
  final ValueChanged<QuickAnswer> onAnswer;

  const _AnswerButtons({required this.onAnswer});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final w = copy.workout;
    Widget button(QuickAnswer answer, String label, String spoken) =>
        FilledButton(
          onPressed: () => onAnswer(answer),
          // Exactly a circle's height, so the row reads as one line.
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            minimumSize: const Size(0, SetCircle.diameter),
            maximumSize: const Size(double.infinity, SetCircle.diameter),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            label,
            semanticsLabel: spoken,
            style: TextStyle(fontSize: t.size.titleLg),
          ),
        );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        button(QuickAnswer.QUICK_ANSWER_EASY, w.quickEasy, w.quickEasySpoken),
        const SizedBox(width: _circleGap),
        button(
          QuickAnswer.QUICK_ANSWER_PERFECT,
          w.quickPerfect,
          w.quickPerfectSpoken,
        ),
        const SizedBox(width: _circleGap),
        button(QuickAnswer.QUICK_ANSWER_HARD, w.quickHard, w.quickHardSpoken),
      ],
    );
  }
}
