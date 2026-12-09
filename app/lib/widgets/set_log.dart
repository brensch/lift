/// The log of done sets, newest first: a full-width row per set — when, how
/// long the rest before it was, a small circle like the set's own on the
/// workout page, whose (in a session), what, and weight × reps — split by
/// hairlines. Notes sit among the sets by the time they were written, the
/// set or the workout each is about on its top line.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/session_state.dart';
import '../logic/set_labels.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// The gap, in ms, between a set that ended at [endedMs] (unix ms) with its
/// rest running to [restUntilMs] and the next set, begun at [beganMs]:
/// resting until the rest ran out (or the next set began, if sooner),
/// yapping after. A set with no rest after it ([restUntilMs] at or before
/// [endedMs]) is all yapping. The same split as the core's workout summary
/// and the heart chart's bands.
({int rest, int yap}) splitGap({
  required int endedMs,
  required int restUntilMs,
  required int beganMs,
}) {
  final restEnd = min(max(restUntilMs, endedMs), beganMs);
  final rest = restEnd - endedMs;
  return (rest: rest > 0 ? rest : 0, yap: beganMs - restEnd);
}

class SetLog extends StatelessWidget {
  final List<ProposedSet> proposedSets;
  final List<CompletedSet> completedSets;
  final void Function(String completedSetId)? onDelete;
  final String? deletableWorkoutId;
  final Map<String, String>? workoutOwnerEmojis;

  /// The workout's notes, and writing one: [onWriteNote] with the note
  /// tapped (null for a new one) and the proposed set it is about ('' the
  /// whole workout). Null: the notes are only shown. Only the sets of
  /// [deletableWorkoutId] (yours) take notes.
  final List<WorkoutNote> notes;
  final void Function(WorkoutNote? note, String setId)? onWriteNote;

  /// Remove a note (swiped away, once confirmed); null: notes stay.
  final void Function(WorkoutNote note)? onDeleteNote;

  /// When true the heading stays pinned and only the rows scroll. Requires
  /// the widget to be given a bounded height (e.g. inside Expanded).
  final bool stickyHeader;

  const SetLog({
    super.key,
    required this.proposedSets,
    required this.completedSets,
    this.onDelete,
    this.deletableWorkoutId,
    this.workoutOwnerEmojis,
    this.notes = const [],
    this.onWriteNote,
    this.onDeleteNote,
    this.stickyHeader = false,
  });

  @override
  Widget build(BuildContext context) {
    final unit = context.watch<SettingsProvider>().weightUnit;
    final proposedById = <String, ProposedSet>{
      for (final p in proposedSets) p.id: p,
    };
    final done = completedSets.where((c) => c.endedAtMs.toInt() > 0).toList()
      ..sort((a, b) => b.endedAtMs.compareTo(a.endedAtMs));

    // Newest first, as the sets are: each goes over the sets done before
    // it was written.
    final byTime = [...notes]..sort((a, b) => b.atMs.compareTo(a.atMs));
    Widget noteRow(WorkoutNote n) {
      final set = n.setId.isEmpty ? null : proposedById[n.setId];
      final edit = onWriteNote == null ? null : () => onWriteNote!(n, n.setId);
      return _Swipe(
        key: ValueKey('note-${n.id}'),
        onNote: edit,
        onDelete: onDeleteNote == null ? null : () => _deleteNote(context, n),
        child: _NoteRow(
          note: n,
          about: set == null
              ? copy.workoutNotes.workoutNote
              : [
                  exerciseName(set.exercise),
                  setLineFor(set, proposedSets),
                ].where((p) => p.isNotEmpty).join(' · '),
          onTap: edit,
        ),
      );
    }

    if (done.isEmpty) {
      final noteRows = [for (final n in byTime) noteRow(n)];
      if (!stickyHeader) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [...noteRows],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ...noteRows,
          Expanded(child: _emptyState(context)),
        ],
      );
    }

    // Whose set only matters with more than one person's sets in the log.
    final hasOwners = done.map((c) => c.workoutId).toSet().length > 1;

    // The gap before each set, from the previous done set of the same
    // workout to this one's start (or its finish, if it was never started):
    // resting until that set's rest ran out, yapping after it, as the heart
    // chart's bands split it.
    final gapBefore = <String, ({int rest, int yap})>{};
    final previous = <String, CompletedSet>{};
    for (final c in done.reversed) {
      final prev = previous[c.workoutId];
      if (prev != null) {
        final ended = prev.endedAtMs.toInt();
        final began = c.startedAtMs.toInt() > 0
            ? c.startedAtMs.toInt()
            : c.endedAtMs.toInt();
        final gap = splitGap(
          endedMs: ended,
          restUntilMs: prev.restUntilMs.toInt(),
          beganMs: began,
        );
        // Shown in whole seconds.
        final rest = gap.rest ~/ 1000;
        final yap = gap.yap ~/ 1000;
        if (rest > 0 || yap > 0) gapBefore[c.id] = (rest: rest, yap: yap);
      }
      previous[c.workoutId] = c;
    }

    final heading = FlatHeading(
      copy.setLog.heading.replaceAll('{n}', '${done.length}'),
    );

    // Newest first: each set, then the gap before it (the yap, then the
    // rest), then the set before.
    bool mine(CompletedSet c) =>
        deletableWorkoutId == null || c.workoutId == deletableWorkoutId;
    var nextNote = 0;
    final rows = <Widget>[
      for (final c in done) ...[
        // The notes written since this set was done, newest first.
        for (
          ;
          nextNote < byTime.length && byTime[nextNote].atMs >= c.endedAtMs;
          nextNote++
        )
          noteRow(byTime[nextNote]),
        // Yours swipe: right to write a note on it, left to delete it.
        _Swipe(
          key: ValueKey('set-${c.id}'),
          onNote: onWriteNote != null && mine(c)
              ? () => onWriteNote!(null, c.proposedSetId)
              : null,
          onDelete: onDelete != null && mine(c)
              ? () => _delete(context, c)
              : null,
          child: _LogRow(
            completed: c,
            proposed: proposedById[c.proposedSetId],
            plan: proposedSets,
            unit: unit,
            ownerEmoji: hasOwners
                ? (workoutOwnerEmojis?[c.workoutId] ?? '')
                : null,
          ),
        ),
        if (gapBefore[c.id] case final gap?)
          _GapRow(rest: gap.rest, yap: gap.yap),
      ],
      // Those written before any set was done.
      for (final n in byTime.skip(nextNote)) noteRow(n),
    ];

    if (!stickyHeader) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [heading, ...rows],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        Expanded(
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 16),
            children: [...rows],
          ),
        ),
      ],
    );
  }

  Widget _emptyState(BuildContext context) {
    final t = context.tokens;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            copy.setLog.emptyTitle,
            style: TextStyle(
              fontSize: t.size.bodyLg,
              fontWeight: t.weight.bold,
              color: t.text,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            copy.setLog.emptyBody,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ],
      ),
    );
  }

  /// Remove [note], once the person says so.
  Future<void> _deleteNote(BuildContext context, WorkoutNote note) async {
    final c = copy.workoutNotes;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(c.deleteTitle),
        content: Text(note.text, maxLines: 3, overflow: TextOverflow.ellipsis),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(c.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(c.delete),
          ),
        ],
      ),
    );
    if (sure ?? false) onDeleteNote?.call(note);
  }

  Future<void> _delete(BuildContext context, CompletedSet completed) async {
    final weightText = formatWeight(
      completed.actualWeight.toDouble(),
      context.read<SettingsProvider>().weightUnit,
      includeUnit: true,
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return AlertDialog(
          title: Text(copy.setLog.deleteTitle),
          content: Text(
            copy.setLog.deleteBody
                .replaceAll('{weight}', weightText)
                .replaceAll('{reps}', '${completed.actualReps}'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(copy.setLog.deleteCancel),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: colorScheme.error,
                foregroundColor: colorScheme.onError,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(copy.setLog.deleteConfirm),
            ),
          ],
        );
      },
    );
    if (confirmed == true) onDelete!(completed.id);
  }
}

class _LogRow extends StatelessWidget {
  final CompletedSet completed;
  final ProposedSet? proposed;
  final List<ProposedSet> plan;
  final WeightUnit unit;

  /// Whose set, in a session; null when it's only ever yours.
  final String? ownerEmoji;

  const _LogRow({
    required this.completed,
    required this.proposed,
    required this.plan,
    required this.unit,
    required this.ownerEmoji,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final proposed = this.proposed;
    final warmup = proposed?.warmup ?? false;
    final target = proposed?.targetReps ?? completed.actualReps;
    final reps = completed.actualReps;
    final finished = DateTime.fromMillisecondsSinceEpoch(
      completed.endedAtMs.toInt(),
    );
    String two(int n) => n.toString().padLeft(2, '0');

    final line = proposed == null ? '' : setLineFor(proposed, plan);
    final weight = formatWeight(completed.actualWeight.toDouble(), unit);

    final ink = warmup ? t.muted : t.text;

    // One line: the time, whose (in a session), the lift and which set it
    // was, then at the right the weight and, last, the set's circle. What
    // can be done to it is a swipe away.
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Row(
        children: [
          // When it finished; the gap before it has rows of its own.
          SizedBox(
            width: 50,
            child: Text(
              '${two(finished.hour)}:${two(finished.minute)}',
              style: t.mono(
                TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  color: t.text,
                ),
              ),
            ),
          ),
          if (ownerEmoji != null) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 24,
              child: Text(
                ownerEmoji!,
                textAlign: TextAlign.center,
                // No taller than the line: an emoji's own line height
                // would make its rows stand out.
                style: TextStyle(fontSize: t.size.bodyLg, height: 1),
              ),
            ),
          ],
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: proposed == null
                        ? '?'
                        : exerciseName(proposed.exercise),
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: ink,
                    ),
                  ),
                  if (line.isNotEmpty) ...[
                    const TextSpan(text: '  '),
                    t.figuresIn(
                      line,
                      TextStyle(fontSize: t.size.small, color: t.muted),
                    ),
                  ],
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          // The weight, then the reps once: in the set's circle.
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: weight),
                TextSpan(
                  text: ' ${weightUnitSuffix(unit)} ',
                  style: TextStyle(fontSize: t.size.caption, color: t.muted),
                ),
                const TextSpan(text: '×'),
              ],
            ),
            style: t.mono(
              TextStyle(
                fontSize: t.size.bodyLg,
                fontWeight: t.weight.bold,
                color: ink,
              ),
            ),
          ),
          const SizedBox(width: 8),
          _MiniCircle(reps: reps, target: target, warmup: warmup),
        ],
      ),
    );
  }
}

/// A row that swipes, as a message does: right (green) to write a note,
/// left (red) to delete. The row springs back; the action does the rest.
/// With neither, it doesn't swipe. A drag begun at the screen's edge is
/// the system's back gesture, not a swipe: it does nothing here.
class _Swipe extends StatefulWidget {
  final VoidCallback? onNote;
  final VoidCallback? onDelete;
  final Widget child;

  const _Swipe({
    super.key,
    required this.onNote,
    required this.onDelete,
    required this.child,
  });

  @override
  State<_Swipe> createState() => _SwipeState();
}

class _SwipeState extends State<_Swipe> {
  /// The drag under way began at an edge (the back gesture).
  bool _fromEdge = false;

  void _down(PointerDownEvent e) {
    final width = MediaQuery.sizeOf(context).width;
    final insets = MediaQuery.systemGestureInsetsOf(context);
    const atLeast = 32.0;
    final x = e.position.dx;
    final fromEdge =
        x < max(insets.left, atLeast) || x > width - max(insets.right, atLeast);
    // At the edge the row doesn't move at all.
    if (fromEdge != _fromEdge) setState(() => _fromEdge = fromEdge);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final note = widget.onNote;
    final delete = widget.onDelete;
    if (note == null && delete == null) return widget.child;
    Widget behind(Color color, IconData icon, Alignment side) => Container(
      color: color,
      alignment: side,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Icon(icon, color: t.onError, size: t.size.title),
    );
    final noteSide = behind(t.success, AppIcons.note, Alignment.centerLeft);
    final deleteSide = behind(t.error, AppIcons.delete, Alignment.centerRight);
    return Listener(
      onPointerDown: _down,
      child: Dismissible(
        key: widget.key!,
        direction: _fromEdge
            ? DismissDirection.none
            : note != null && delete != null
            ? DismissDirection.horizontal
            : note != null
            ? DismissDirection.startToEnd
            : DismissDirection.endToStart,
        dismissThresholds: const {
          DismissDirection.startToEnd: 0.25,
          DismissDirection.endToStart: 0.25,
        },
        background: note != null ? noteSide : deleteSide,
        secondaryBackground: note != null && delete != null ? deleteSide : null,
        confirmDismiss: (direction) async {
          if (_fromEdge) return false;
          if (direction == DismissDirection.startToEnd) {
            (note ?? delete)?.call();
          } else {
            (delete ?? note)?.call();
          }
          return false;
        },
        child: widget.child,
      ),
    );
  }
}

/// A note, at the time it was written: the time where a set's is, then
/// the note icon, what it is about (the lift and which set, or the
/// workout) and under that the words, on as many lines as they take.
class _NoteRow extends StatelessWidget {
  final WorkoutNote note;
  final String about;
  final VoidCallback? onTap;

  const _NoteRow({
    required this.note,
    required this.about,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final at = DateTime.fromMillisecondsSinceEpoch(note.atMs.toInt());
    String two(int n) => n.toString().padLeft(2, '0');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 50,
                child: Text(
                  '${two(at.hour)}:${two(at.minute)}',
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Icon(AppIcons.note, size: t.size.body, color: t.muted),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          // Left unsubmitted: written, not yet said.
                          if (note.draft)
                            TextSpan(
                              text: '${copy.workoutNotes.draftTag} · ',
                              style: TextStyle(color: t.overdue),
                            ),
                          TextSpan(text: about),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: t.size.small,
                        fontWeight: t.weight.bold,
                        color: t.muted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      note.text,
                      style: TextStyle(fontSize: t.size.body, color: t.text),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The stretch between two sets, as one thin row: resting (the set
/// before's rest running) then yapping (rest over, the next set not begun),
/// each as wide as its share of the time, its text in the heart chart's
/// colour, a hairline between them.
class _GapRow extends StatelessWidget {
  final int rest;
  final int yap;

  const _GapRow({required this.rest, required this.yap});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget part(int seconds, String label, Color color, bool leading) =>
        _GapPart(
          seconds: seconds,
          label: label,
          color: color,
          leading: leading,
        );
    final resting = part(rest, copy.workout.resting, t.resting, true);
    final yapping = part(yap, copy.workout.yapping, t.yapping, rest <= 0);
    return Container(
      height: 24,
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: rest <= 0 || yap <= 0
          ? (rest > 0 ? resting : yapping)
          : LayoutBuilder(
              builder: (context, constraints) {
                // Split by time, but neither part narrower than its words.
                final total = constraints.maxWidth - 1;
                final restLeast = _GapPart.least(
                  context,
                  rest,
                  copy.workout.resting,
                  leading: true,
                );
                final yapLeast = _GapPart.least(
                  context,
                  yap,
                  copy.workout.yapping,
                  leading: false,
                );
                var restWidth = total * rest / (rest + yap);
                if (restLeast + yapLeast <= total) {
                  restWidth = restWidth.clamp(restLeast, total - yapLeast);
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: restWidth, child: resting),
                    VerticalDivider(width: 1, thickness: 1, color: t.hairline),
                    Expanded(child: yapping),
                  ],
                );
              },
            ),
    );
  }
}

/// One part of a gap: its time and what it was, as much of that as fits.
class _GapPart extends StatelessWidget {
  final int seconds;
  final String label;
  final Color color;

  /// First in its row: its text lines up with the sets' times.
  final bool leading;

  const _GapPart({
    required this.seconds,
    required this.label,
    required this.color,
    required this.leading,
  });

  static TextStyle _style(BuildContext context, Color? color) {
    final t = context.tokens;
    return t.mono(
      TextStyle(
        fontSize: t.size.caption,
        fontWeight: t.weight.bold,
        color: color,
      ),
    );
  }

  static String _full(int seconds, String label) =>
      '${formatRestClock(seconds)}  $label';

  static double _start(bool leading) => leading ? 16 : 8;

  static double _width(BuildContext context, String text) => (TextPainter(
    // Measured as drawn: in the page's own text style.
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(_style(context, null)),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout()).width;

  /// The width a part needs to show its time and label whole.
  static double least(
    BuildContext context,
    int seconds,
    String label, {
    required bool leading,
  }) => _start(leading) + _width(context, _full(seconds, label)) + 8;

  @override
  Widget build(BuildContext context) {
    final style = _style(context, color);
    final time = formatRestClock(seconds);
    final full = _full(seconds, label);
    final start = _start(leading);
    return LayoutBuilder(
      builder: (context, constraints) {
        // On a row too narrow for both parts whole, as much as fits.
        final room = constraints.maxWidth - start - 8;
        final text = _width(context, full) <= room
            ? full
            : _width(context, time) <= room
            ? time
            : null;
        return Padding(
          padding: EdgeInsets.only(left: start, right: 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: text == null
                ? null
                : Text(text, maxLines: 1, softWrap: false, style: style),
          ),
        );
      },
    );
  }
}

/// The set's circle in small, as on the workout page: ink for every rep,
/// amber when short, an outline for a warmup.
class _MiniCircle extends StatelessWidget {
  final int reps;
  final int target;
  final bool warmup;

  const _MiniCircle({
    required this.reps,
    required this.target,
    required this.warmup,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final (fill, ring, ink) = warmup
        ? (Colors.transparent, t.outline, t.muted)
        : reps >= target
        ? (t.text, t.text, t.background)
        : reps == 0
        ? (Colors.transparent, t.short, t.short)
        : (t.short, t.short, t.text);
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(color: ring, width: 1.5),
      ),
      // Three figures still fit in it.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Text(
            '$reps',
            style: t.mono(
              TextStyle(
                fontSize: t.size.caption,
                fontWeight: t.weight.bold,
                color: ink,
                height: 1,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
