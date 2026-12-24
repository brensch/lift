import 'dart:async';
import 'dart:ui';
import 'package:material_ui/material_ui.dart';

import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../gen/copy.dart';
import '../../logic/exercise_blocks.dart';
import '../../providers/workout_provider.dart';
import '../../widgets/common/quiet_link.dart';
import 'save_workout_page.dart';
import '../../widgets/dialogs/weight_adjust_sheet.dart';
import '../../widgets/exercise_picker.dart';
import '../../widgets/following_line.dart';
import '../../widgets/notifications_off_notice.dart';
import '../../widgets/workout_bar/workout_focus.dart';
import 'exercise_section.dart';
import 'section_workout.dart';
import 'workout_note.dart';
import 'workout_panels.dart';
import '../../theme/theme_spec.dart';
import '../../tutorial/sandbox_pages.dart';
import '../../tutorial/tutorial_target.dart';
import '../workout_tutorial_screen.dart';

class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({super.key});

  @override
  State<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends State<WorkoutScreen> {
  /// The exercise in hand, so a tap on the banner can bring it into view.
  /// Each section's own key, by its first lift, kept for good: a key that
  /// moved with focus would build the newly focused exercise afresh,
  /// snapping in what should slide. Never another section's: split, a
  /// superset's lifts must not share one (two sections on one key break
  /// one of them).
  final _ownKeys = <String, GlobalKey>{};

  /// Each lift's section's key, for scrolling to the one in hand.
  final _sectionKeys = <String, GlobalKey>{};

  /// [section]'s key, filed under each of its lifts (focus names one of
  /// a superset's lifts, any of them).
  GlobalKey _sectionKey(List<ExerciseBlock> section) {
    final key = _ownKeys[section.first.stableId] ??= GlobalKey();
    for (final b in section) {
      _sectionKeys[b.stableId] = key;
    }
    return key;
  }

  BuildContext? get _focusContext =>
      _focusedId == null ? null : _sectionKeys[_focusedId]?.currentContext;

  /// The last request answered: a tap made from another page lands before
  /// this screen is built, so it catches up on its first frame.
  static int _answered = 0;

  /// The exercise in hand at the last build: when it changes (the last
  /// exercise is finished), the next one scrolls up to the top.
  String? _focusedId;

  /// The exercises still to finish at the last build: one that has left
  /// this for the finished ones was finished just now, and folds away
  /// before your eyes instead of turning up folded.
  Set<String> _unfinishedIds = const {};

  void _scrollFocusToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _focusContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void initState() {
    super.initState();
    workoutFocusRequests.addListener(_showFocus);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (workoutFocusRequests.value != _answered) _showFocus();
    });
  }

  /// The tutorial has been asked about: once is enough.
  bool _tutorialChecked = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Only once this page is what's on show (a workout may start from the
    // watch with another page open): then, and not over that page.
    if (_tutorialChecked || SandboxPages.maybeOf(context) != null) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _tutorialChecked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(maybeShowWorkoutTutorial(context));
    });
  }

  @override
  void dispose() {
    workoutFocusRequests.removeListener(_showFocus);
    super.dispose();
  }

  /// To the workout view, scrolled so the exercise in hand sits at the
  /// bottom, just above the banner.
  void _showFocus() {
    if (!mounted) return;
    _answered = workoutFocusRequests.value;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _focusContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 1,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final sandbox = SandboxPages.maybeOf(context) != null;

    if (wp.workout == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final blocks = wp.exerciseBlocks;
    final isEnded = wp.isWorkoutEnded;
    final focusedBlock = _focusedBlock(wp, blocks);
    final focusedId = focusedBlock?.stableId;
    if (focusedId != _focusedId) {
      // Not on the first build: only moving on to the next exercise scrolls.
      if (_focusedId != null && focusedId != null) {
        _scrollFocusToTop();
      }
      _focusedId = focusedId;
    }
    // The list's sections: a lone lift, or a superset's lifts as one.
    // Completed ones stay pinned at the top of the list; only the
    // unfinished ones below them can be dragged/reordered, a group whole.
    final sections = sectionsOf(blocks);
    bool sectionDone(List<ExerciseBlock> s) =>
        s.every((b) => _isBlockCompleted(b, wp));
    String idOf(List<ExerciseBlock> s) => s.first.stableId;
    bool isFocused(List<ExerciseBlock> s) =>
        focusedId != null && s.any((b) => b.stableId == focusedId);
    final completedSections = sections
        .where(sectionDone)
        .toList(growable: false);
    final unfinishedSections = sections
        .where((s) => !sectionDone(s))
        .toList(growable: false);
    final justFinished = {
      for (final s in completedSections)
        if (_unfinishedIds.contains(idOf(s))) idOf(s),
    };
    _unfinishedIds = {for (final s in unfinishedSections) idOf(s)};

    // Overall progress for the first row's hairline: every set still in the
    // plan (warmups and calibration rungs included, cancelled ones not), so
    // each Done moves it. An exercise still finding its weight has no
    // working sets yet; its planned ones count as still to come.
    var totalSets = 0;
    var doneSets = 0;
    for (final g in blocks) {
      final sets = g.sets.where((s) => !s.cancelled).toList();
      totalSets += sets.length;
      final calibrating =
          sets.any((s) => s.calibration) &&
          !sets.any((s) => !s.warmup && !s.calibration);
      if (calibrating) totalSets += wp.logFor(g.exercise)?.decision.sets ?? 0;
      // A warmup skipped or passed by is behind you: it counts as done, so
      // the bar reaches the end when the workout does.
      doneSets += sets
          .where((s) => wp.isSetDone(s.id) || wp.isPassedWarmup(s))
          .length;
    }
    final overallProgress = totalSets == 0 ? 0.0 : doneSets / totalSets;

    // The header shows the workout's name, without the "YYYY/MM/DD - "
    // prefix workouts are stored with.
    final sessionTitle =
        RegExp(
          r'^\d{4}/\d{2}/\d{2}\s*[-–—]\s*(.*)$',
        ).firstMatch(wp.workout!.name)?.group(1)?.trim() ??
        wp.workout!.name;

    final sectionWorkout = SectionWorkout.mine(wp);
    final divider = Divider(
      height: 1,
      thickness: 1,
      color: context.tokens.hairline,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── The first row: the workout's name, multiplayer and the menu;
        // progress as a hairline under it.
        WorkoutRow(title: sessionTitle),
        LinearProgressIndicator(
          value: overallProgress.clamp(0.0, 1.0),
          minHeight: 2,
          backgroundColor: context.tokens.hairline,
          valueColor: AlwaysStoppedAnimation(context.tokens.primary),
        ),
        // Notifications off: nothing on the lock screen, and why.
        if (!sandbox) const NotificationsOffNotice(),

        // ── The workout: every exercise, full width ──
        Expanded(
          child: ListView(
            physics: const ClampingScrollPhysics(),
            padding: EdgeInsets.zero,
            children: [
              // Whom it follows, when it follows a partner's.
              if (!sandbox) const FollowingLine(),
              // With nothing in hand (every set done) the line has no
              // exercise to sit with: it heads the list.
              if (focusedBlock == null)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: WorkoutNote(),
                ),
              // Done exercises stay pinned at the top; the rest drag
              // into any order by their grip.
              for (final section in completedSections) ...[
                ExerciseSection(
                  key: ValueKey('section-${idOf(section)}'),
                  blocks: section,
                  workout: sectionWorkout,
                  focused: false,
                  finished: true,
                  justFinished: justFinished.contains(idOf(section)),
                  onEdit: isEnded
                      ? null
                      : (block) => editExercise(context, wp, block),
                ),
                divider,
              ],
              TutorialTarget(
                id: 'workout_lifts',
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: unfinishedSections.length,
                  // onReorderItem hands back a newIndex already adjusted
                  // for the removed item, so no manual `newIndex -= 1`.
                  onReorderItem: (oldIndex, newIndex) {
                    if (isEnded || unfinishedSections.length < 2) return;
                    HapticFeedback.mediumImpact();
                    final items = List<List<ExerciseBlock>>.from(
                      unfinishedSections,
                    );
                    items.insert(newIndex, items.removeAt(oldIndex));
                    unawaited(
                      wp.reorderExercises([
                        for (final s in [...completedSections, ...items])
                          for (final b in s) b.exercise,
                      ]),
                    );
                  },
                  proxyDecorator: (child, index, animation) => AnimatedBuilder(
                    animation: animation,
                    builder: (context, child) => Material(
                      elevation: lerpDouble(
                        0,
                        6,
                        Curves.easeInOut.transform(animation.value),
                      )!,
                      color: context.tokens.background,
                      child: child,
                    ),
                    child: child,
                  ),
                  itemBuilder: (context, idx) {
                    final section = unfinishedSections[idx];
                    final focused = isFocused(section);
                    return Column(
                      key: ValueKey('reorder-${idOf(section)}'),
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        TutorialTarget(
                          id: 'workout_section_$idx',
                          child: ExerciseSection(
                            key: _sectionKey(section),
                            blocks: section,
                            workout: sectionWorkout,
                            focused: focused,
                            finished: false,
                            note: WorkoutNote(live: focused),
                            dragIndex: isEnded || unfinishedSections.length < 2
                                ? null
                                : idx,
                            onEdit: isEnded
                                ? null
                                : (block) => editExercise(context, wp, block),
                          ),
                        ),
                        divider,
                      ],
                    );
                  },
                ),
              ),
              if (!isEnded) ...[
                TutorialTarget(
                  id: 'workout_add',
                  child: AddExerciseRow(
                    onTap: () async {
                      // Following a partner: asked before the picker opens.
                      if (!await wp.mayEditShape() || !context.mounted) return;
                      _showAddExercise(context, wp);
                    },
                  ),
                ),
                divider,
                if (wp.lastChange case final last?) ...[
                  UndoRow(last, onTap: () => unawaited(wp.undoLastChange())),
                  divider,
                ],
              ],

              // Ending: a quiet link to the save page, which saves it,
              // throws it away or goes back to it.
              if (!isEnded)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  child: TutorialTarget(
                    id: 'workout_end',
                    child: QuietLink(
                      label: copy.workout.endWorkout,
                      onPressed: () => openSaveWorkout(context),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// The set waiting on its Easy/Hard answer; '' when none is. Until it's
  /// answered (or another set is started) the workout hasn't moved on.
  static String _openQuestion(WorkoutProvider wp) =>
      wp.isWorkoutEnded ? '' : wp.questionSetId;

  static bool _isBlockCompleted(ExerciseBlock block, WorkoutProvider wp) {
    // Asked about its last set: it stays open, with the buttons in its row.
    final question = _openQuestion(wp);
    if (question.isNotEmpty && block.sets.any((s) => s.id == question)) {
      return false;
    }
    final workingSets = block.workingSets;
    return workingSets.isNotEmpty &&
        workingSets.every((s) => wp.isSetDone(s.id));
  }

  static ExerciseBlock? _focusedBlock(
    WorkoutProvider wp,
    List<ExerciseBlock> blocks,
  ) {
    // The lift being asked about, before the one up next.
    final focusedSet =
        wp.proposedSetById(_openQuestion(wp)) ?? wp.doneTargetSet;
    if (focusedSet == null) return null;
    // The would-be set a rung is waiting on is not in the plan yet; its
    // exercise's block is still the one in focus.
    return blocks.cast<ExerciseBlock?>().firstWhere(
          (block) => block!.sets.any((set) => set.id == focusedSet.id),
          orElse: () => null,
        ) ??
        blocks.cast<ExerciseBlock?>().firstWhere(
          (block) => block!.exercise == focusedSet.exercise,
          orElse: () => null,
        );
  }

  /// The same page as the workout editor's. Only lifts are picked: the core
  /// plans weight, sets, reps, rest and warmups for each, as at a start.
  void _showAddExercise(BuildContext context, WorkoutProvider wp) =>
      showExercisePicker(
        context: context,
        already: {for (final b in wp.exerciseBlocks) b.exercise},
        onAdd: (picked) => unawaited(addLifts(context, wp, picked)),
      );
}
