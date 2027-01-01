/// The banner under every screen while a workout is live: where everyone
/// is. A status bar per partner (at most three in view, the rest a scroll
/// away), yours always at the bottom, and under the partners the timers
/// and stopwatches added on the Time page, with their own buttons, and a
/// change to the workout waiting for your yes. Sets
/// are started and logged on their circles. A line on top says, when a lift
/// comes up, why its numbers are what they are — and during someone's
/// first workout, what to do next instead.
library;

import 'package:fixnum/fixnum.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'quick_question.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/group.pb.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/session_state.dart';
import '../../logic/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/multiplayer_provider.dart';
import '../../providers/workout_provider.dart';
import '../../screens/workout/live_set_circle.dart';
import '../../logic/workout_timers.dart';
import '../../screens/workout/section_workout.dart';
import '../../screens/workout/set_circle.dart';
import '../../screens/workout/timer_row.dart';
import '../../services/app_navigation.dart';
import '../../screens/workout/workout_pages.dart';
import '../../screens/workout/workout_panels.dart';
import '../../theme/app_icons.dart';
import '../../tutorial/sandbox_pages.dart';
import '../../tutorial/tutorial_target.dart';
import '../../theme/theme_spec.dart';
import '../common/horizontal_shaker.dart';
import '../../logic/motivation.dart';
import '../../screens/workout/save_workout_page.dart';
import '../dialogs/motivation_dialog.dart';
import '../dialogs/participant_workout_modal.dart';
import '../dialogs/set_edit_sheet.dart';
import '../dialogs/weight_adjust_sheet.dart';
import '../change_card.dart';
import '../participant_ticker.dart';
import '../seconds_builder.dart';
import '../waiting_changes.dart' show senderUser;
import '../workout_status_box.dart';
import 'workout_focus.dart';

/// Partner bars in view before the stack scrolls.
const _maxPartnersInView = 3;
const _gap = 6.0;

/// The bar's drawer folded away while a question over the page needs the
/// room, and out again after if it was.
final workoutBarFolded = ValueNotifier<bool>(false);

class WorkoutBottomBar extends StatefulWidget {
  const WorkoutBottomBar({super.key});

  @override
  State<WorkoutBottomBar> createState() => _WorkoutBottomBarState();
}

class _WorkoutBottomBarState extends State<WorkoutBottomBar>
    with SingleTickerProviderStateMixin {
  /// How far the partners' boxes are out: 1 open, 0 tucked away, a box
  /// with how many are training in their place. Dragging the banner moves it under the finger; letting
  /// go settles it by the fling, or by whichever end is nearer.
  late final AnimationController _open;

  /// The open stack's height, measured, so the drag maps pixel for pixel.
  final _stackKey = GlobalKey();
  double _stackHeight = 200;

  /// Its workout's timers.
  late final WorkoutTimers _timers;

  @override
  void initState() {
    super.initState();
    _timers = context.read<WorkoutProvider>().timers;
    _open = AnimationController(
      vsync: this,
      value: 1,
      duration: const Duration(milliseconds: 220),
    );
    _timers.roster.addListener(_timersChanged);
    _timers.editing.addListener(_editingChanged);
    workoutBarFolded.addListener(_folded);
  }

  /// Whether the drawer was out when it was folded for a question.
  bool _wasOpen = false;

  void _folded() {
    if (!mounted) return;
    if (workoutBarFolded.value) _wasOpen = _open.value >= 0.5;
    if (!_wasOpen) return;
    _open.animateTo(workoutBarFolded.value ? 0 : 1, curve: Curves.easeOut);
  }

  /// A timer's length being typed: the bar rides up over the keyboard,
  /// which would otherwise cover it.
  void _editingChanged() {
    if (mounted) setState(() {});
  }

  /// One added: the drawer comes out to show it.
  void _timersChanged() {
    if (!mounted) return;
    setState(() {});
    _open.animateTo(1, curve: Curves.easeOut);
  }

  /// A change's rows in the drawer, about six of them: more scroll.
  static const _changeRowsMaxHeight = 290.0;

  /// The change the drawer last came out for.
  String? _openedFor;

  /// A change that has just turned up: a light buzz, and the drawer comes
  /// out to show it. Once: not again when it is back after a question.
  void _openFor(String? changeId) {
    if (changeId == null || changeId == _openedFor) return;
    _openedFor = changeId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      HapticFeedback.lightImpact();
      _open.animateTo(1, curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _timers.roster.removeListener(_timersChanged);
    _timers.editing.removeListener(_editingChanged);
    workoutBarFolded.removeListener(_folded);
    _open.dispose();
    super.dispose();
  }

  /// The circle, for the tutorial to point at, its ring included.
  static Widget _spotlit(Widget circle) => TutorialTarget(
    id: 'workout_circle',
    radius: const BorderRadius.all(Radius.circular(SetCircle.diameter)),
    grow: SetCircle.outlineNext * 2,
    child: circle,
  );

  void _measure() {
    final box = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize && box.size.height > 0) {
      _stackHeight = box.size.height;
    }
  }

  void _onDragUpdate(DragUpdateDetails d) {
    _measure();
    final range = _stackHeight.clamp(1.0, 2000.0);
    _open.value -= (d.primaryDelta ?? 0) / range;
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    final open = v.abs() > 300 ? v < 0 : _open.value >= 0.5;
    _open.animateTo(open ? 1 : 0, curve: Curves.easeOut);
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final mp = context.watch<MultiplayerProvider>();
    final auth = context.read<AuthProvider>();
    if (!wp.hasActiveWorkout) return const SizedBox.shrink();
    // Typing on a page (a note, say): the keyboard comes up over the bar,
    // which stays where it is (the page above makes room for the rest of
    // the keyboard: `WorkoutBarFrame`), so nothing jumps.

    // The tutorial's sandbox, outside the router, is the workout page.
    final onWorkoutPage = (routerPath(context) ?? '/') == '/';

    return MomentsBuilder(
      // Who is up next, the order of the partners' boxes and the sets in
      // them change only as someone's rest runs out; the clocks in the
      // bands and the workout's own box count each second on their own.
      moments: [
        wp.stateSnapshot?.restUntilMs.toInt() ?? 0,
        for (final p in mp.participants)
          if (p.hasStateSnapshot()) p.stateSnapshot.restUntilMs.toInt(),
      ],
      builder: (context, nowMs) {
        final t = context.tokens;
        final snapshot = wp.stateSnapshot;
        ParticipantVisualStatus youAt(int nowMs) => workoutVisualStatus(
          snapshot: snapshot,
          set: wp.doneTargetSet,
          completedSets: wp.completedSets,
          nowMs: nowMs,
          tokens: t,
        );
        final you = youAt(nowMs);
        // The log, the quote, your heart rate and the
        // workout's clock: each a box that opens its own.
        final workout = wp.workout;
        final ended = workout != null && workout.endedAtMs != Int64.ZERO;
        // The exercise of the set in hand: the pencil by its weight edits it.
        final editBlock = wp.exerciseBlocks
            .where((b) => b.exercise == you.proposedSet?.exercise)
            .firstOrNull;
        final startedAtMs = workout?.startedAtMs.toInt() ?? 0;
        int elapsedAt(int nowMs) => startedAtMs == 0
            ? 0
            : secondsUp(
                (ended ? workout.endedAtMs.toInt() : nowMs) - startedAtMs,
              );
        final figure = t.mono(
          TextStyle(
            fontSize: t.size.bodyLg,
            fontWeight: t.weight.bold,
            color: t.text,
            height: 1,
          ),
        );

        // Soonest to lift first: the bottom of the stack, next to yours.
        final others =
            mp.participants
                .where((p) => p.user.id.isNotEmpty && p.user.id != auth.userId)
                .toList()
              ..sort(
                (a, b) => compareParticipantsByNextWorkout(a, b, nowMs: nowMs),
              );
        final nextToLift = computeNextToLiftUserId(
          myUserId: auth.userId,
          participants: mp.participants,
          nowMs: nowMs,
          state: stateAt(snapshot, nowMs),
          restUntilMs: snapshot?.restUntilMs.toInt() ?? 0,
          nextSet: wp.nextPendingSet,
        );

        bool barbell(ProposedSet? set) =>
            set != null &&
            wp.equipmentOf(set.exercise) ==
                EquipmentKind.EQUIPMENT_KIND_BARBELL;

        Widget partnerCard(ParticipantStatus p, {Key? key}) {
          final status = describeParticipantStatus(p, tokens: t, nowMs: nowMs);
          final upNext = nextToLift == p.user.id;
          return GestureDetector(
            key: key,
            behavior: HitTestBehavior.opaque,
            onTap: onWorkoutPage
                ? () => fromBar(
                    context,
                    (page) => showParticipantWorkoutModal(page, p),
                  )
                : () => fromBar(context, (page) => page.go('/'), home: true),
            child: HorizontalShaker(
              active: upNext,
              child: StatusBox(
                emoji: participantProfileEmoji(p),
                profileColor: participantProfileColor(p),
                status: (nowMs) =>
                    describeParticipantStatus(p, tokens: t, nowMs: nowMs),
                clockOrigins: p.hasStateSnapshot()
                    ? stageOrigins(p.stateSnapshot)
                    : const [],
                upNext: upNext,
                compact: true,
                set: status.proposedSet,
                barbell: barbell(status.proposedSet),
                plan: p.proposedSets,
              ),
            ),
          );
        }

        final timers = workout == null
            ? const <WorkoutTimer>[]
            : _timers.of(workout.id);
        // Waiting for your yes; not over a set's how-did-it-go question. A
        // whole lift's can go unanswered, so it doesn't hide this.
        final change = wp.askingSetId.isEmpty || wp.asksLift
            ? wp.workoutChange
            : null;
        _openFor(change?.id);
        // What drags away: the partners' boxes, the timers under them, then
        // a change waiting for an answer.
        final drawer = others.isNotEmpty || timers.isNotEmpty || change != null;
        // Not in the tutorial, which points at what is in it.
        final draggable = drawer && SandboxPages.maybeOf(context) == null;

        final iAmNext = nextToLift != null && nextToLift == auth.userId;
        final justDoneId = ended ? '' : wp.askingSetId;
        final justDone = justDoneId.isEmpty || justDoneId == wp.questionSetId
            ? null
            : wp.proposedSetById(justDoneId);
        // A paced set of as many as they can: how many there really were.
        final howMany =
            justDone != null && WorkoutProvider.asksHowMany(justDone);
        // A set is still held in the banner -- through its Easy/Hard answer, or
        // the orange "one less" countdown after it. Until it is behind you the
        // workout has not moved on: nothing is up next, no first-time card, and
        // it is not "all done" even if this was the last set.
        final held = !ended && wp.askingSetId.isNotEmpty;
        // A finished lift's question holds nothing up: the last one's can be
        // left, and the workout ended.
        final allDone = you.proposedSet == null && (!held || wp.asksLift);
        // While the held set is being answered, the band asks the question
        // rather than showing the state: nothing is "Ready" until it's answered.
        final asking = !ended && wp.questionSetId.isNotEmpty;
        // The set being asked about: present but hidden behind its question, so
        // the answer always has a row — even on the last set, where there is no
        // next set to stand in for it.
        final questioned = asking ? wp.proposedSetById(wp.questionSetId) : null;
        // Then what the answer made next time, for a moment, in its place.
        final told = ended || held ? null : wp.told;
        final toldSet = told == null
            ? null
            : wp.proposedSets
                  .where((s) => s.exercise == told.exercise)
                  .firstOrNull;

        return GestureDetector(
          // The banner is the way back to where you're up to: the workout
          // page, scrolled to the exercise in hand.
          onTap: () => fromBar(context, (page) {
            if (!onWorkoutPage) page.go('/');
            requestWorkoutFocus();
          }, home: true),
          onVerticalDragUpdate: draggable ? _onDragUpdate : null,
          onVerticalDragEnd: draggable ? _onDragEnd : null,
          child: _OverKeyboard(
            child: Container(
              decoration: BoxDecoration(
                color: t.surfaceHigh,
                border: Border(
                  top: BorderSide(color: t.outline.withValues(alpha: 0.5)),
                ),
              ),
              child: SafeArea(
                top: false,
                // Taller than the screen (turned sideways, for the moment
                // a fullscreen timer takes to turn back upright): cut off at
                // the top, the bottom where it is, rather than spilling.
                child: SingleChildScrollView(
                  reverse: true,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (drawer)
                          // The handle: the banner drags down to tuck the
                          // partners and timers away, up to bring them back.
                          Center(
                            child: Container(
                              width: 36,
                              height: 4,
                              margin: const EdgeInsets.only(bottom: 8),
                              color: t.outline,
                            ),
                          ),
                        // Each only as wide as what it shows: to the right, the
                        // workout's; to the left, with the partners tucked away,
                        // how many are training (a tap brings them back).
                        // One row, shrunk whole to fit a narrow phone rather
                        // than spill off it, so every box stays the same size:
                        // at least as wide as the bar, the partners' count at
                        // its left, the workout's boxes at its right.
                        LayoutBuilder(
                          builder: (context, constraints) => FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                minWidth: constraints.maxWidth,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  if (drawer)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        right: _gap,
                                      ),
                                      child: AnimatedBuilder(
                                        animation: _open,
                                        builder: (context, child) =>
                                            IgnorePointer(
                                              ignoring: _open.value > 0.5,
                                              child: Opacity(
                                                opacity: 1 - _open.value,
                                                child: child,
                                              ),
                                            ),
                                        child: OpenBox(
                                          tooltip: copy.menu.multiplayer,
                                          onTap: () => _open.animateTo(
                                            1,
                                            curve: Curves.easeOut,
                                          ),
                                          children: [
                                            if (others.isNotEmpty) ...[
                                              Icon(
                                                AppIcons.multiplayer,
                                                size: t.size.bodyLg,
                                                color: t.text,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '${others.length + 1}',
                                                style: figure,
                                              ),
                                            ],
                                            if (others.isNotEmpty &&
                                                timers.isNotEmpty)
                                              const SizedBox(width: 10),
                                            if (timers.isNotEmpty) ...[
                                              Icon(
                                                AppIcons.timer,
                                                size: t.size.bodyLg,
                                                color: t.text,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                '${timers.length}',
                                                style: figure,
                                              ),
                                            ],
                                            if (change != null) ...[
                                              if (others.isNotEmpty ||
                                                  timers.isNotEmpty)
                                                const SizedBox(width: 10),
                                              Icon(
                                                AppIcons.notifications,
                                                size: t.size.bodyLg,
                                                color: t.primary,
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    )
                                  else
                                    const SizedBox.shrink(),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TutorialTarget(
                                        id: 'workout_log_button',
                                        radius: t.brMd,
                                        child: OpenBox(
                                          tooltip: copy.workoutPage.tabLog,
                                          onTap: () =>
                                              fromBar(context, openWorkoutLog),
                                          children: [
                                            Icon(
                                              AppIcons.log,
                                              size: t.size.bodyLg,
                                              color: t.text,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              copy.workoutPage.tabLog,
                                              style: TextStyle(
                                                fontSize: t.size.bodyLg,
                                                fontWeight: t.weight.bold,
                                                color: t.text,
                                                height: 1,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      if (workout != null) ...[
                                        const SizedBox(width: _gap),
                                        TutorialTarget(
                                          id: 'workout_motivation',
                                          radius: t.brMd,
                                          child: OpenBox(
                                            tooltip: copy.motivation.title,
                                            onTap: () => fromBar(
                                              context,
                                              (page) => showMotivationDialog(
                                                page,
                                                motivationFor(workout),
                                              ),
                                            ),
                                            children: [
                                              Text(
                                                copy.motivation.button,
                                                style: TextStyle(
                                                  fontSize: t.size.bodyLg,
                                                  fontWeight: t.weight.bold,
                                                  color: t.text,
                                                  height: 1,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                      const SizedBox(width: _gap),
                                      OpenBox(
                                        tooltip: copy.workoutPage.tabHeart,
                                        onTap: () =>
                                            fromBar(context, openWorkoutHeart),
                                        children: [
                                          Icon(
                                            AppIcons.heart,
                                            size: t.size.bodyLg,
                                            color: t.heart,
                                          ),
                                          if (!ended)
                                            // Its own listener: each beat
                                            // redraws only the figure.
                                            ValueListenableBuilder(
                                              valueListenable: wp.latestBeat,
                                              builder: (context, beat, _) =>
                                                  beat == null || beat.bpm <= 0
                                                  ? const SizedBox.shrink()
                                                  : Padding(
                                                      padding:
                                                          const EdgeInsets.only(
                                                            left: 6,
                                                          ),
                                                      child: Text(
                                                        '${beat.bpm.round()}',
                                                        style: figure,
                                                      ),
                                                    ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(width: _gap),
                                      TutorialTarget(
                                        id: 'workout_clock_button',
                                        radius: t.brMd,
                                        child: OpenBox(
                                          tooltip: copy.clockPage.title,
                                          onTap: () => fromBar(
                                            context,
                                            openWorkoutClock,
                                          ),
                                          children: [
                                            Icon(
                                              AppIcons.clock,
                                              size: t.size.bodyLg,
                                              color: t.muted,
                                            ),
                                            const SizedBox(width: 6),
                                            SecondsBuilder(
                                              origins: [
                                                if (startedAtMs != 0 && !ended)
                                                  startedAtMs,
                                              ],
                                              builder: (context, nowMs) => Text(
                                                formatElapsedClock(
                                                  elapsedAt(nowMs),
                                                ),
                                                style: figure,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: _gap),
                        // The partners' boxes and the timers, drawn away
                        // under the finger; tucked, nothing of them is left.
                        // Always built, so the last timer can fade out.
                        AnimatedBuilder(
                          animation: _open,
                          builder: (context, child) => ClipRect(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              heightFactor: _open.value,
                              child: Opacity(
                                opacity: _open.value,
                                child: child,
                              ),
                            ),
                          ),
                          child: KeyedSubtree(
                            key: _stackKey,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (others.isNotEmpty)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: _gap,
                                    ),
                                    child: _PartnerStack(
                                      count: others.length,
                                      builder: (i, key) =>
                                          partnerCard(others[i], key: key),
                                    ),
                                  ),
                                // Always under the partners, next to yours.
                                _FadingTimers(timers: timers),
                                // Something waiting for your yes, nearest
                                // your own box.
                                if (change != null)
                                  Padding(
                                    padding: const EdgeInsets.only(
                                      bottom: _gap,
                                    ),
                                    child: ChangeCard(
                                      key: ValueKey('change-${change.id}'),
                                      change: change,
                                      user: senderUser(
                                        mp.trainingPartners,
                                        change.from,
                                      ),
                                      onAnswer: wp.answerChanges,
                                      rowsMaxHeight: _changeRowsMaxHeight,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        HorizontalShaker(
                          active: iAmNext,
                          child: TutorialTarget(
                            id: 'workout_status',
                            radius: t.brMd,
                            child: StatusBox(
                              emoji: normalizedProfileEmoji(auth.profileEmoji),
                              profileColor: profileColorFromHex(
                                auth.profileColorHex,
                              ),
                              status: (nowMs) {
                                final band = youAt(nowMs);
                                // While the held set is being answered, the band
                                // asks the question rather than showing the state.
                                return asking || howMany
                                    ? ParticipantVisualStatus(
                                        stateLabel: asking
                                            ? copy.workout.quickQuestion
                                            : copy.workout.howMany,
                                        stateColor: t.yapping,
                                        timerText: band.timerText,
                                        left: band.left,
                                      )
                                    : band;
                              },
                              clockOrigins: stageOrigins(snapshot),
                              upNext: iAmNext,
                              // A set just done stays a moment, its circle there to
                              // tap reps off before the next set comes up; a set being
                              // asked about anchors the row behind its question.
                              set:
                                  justDone ??
                                  questioned ??
                                  toldSet ??
                                  you.proposedSet,
                              barbell: barbell(
                                justDone ??
                                    questioned ??
                                    toldSet ??
                                    you.proposedSet,
                              ),
                              plan: wp.proposedSets,
                              circle: justDone != null
                                  ? _spotlit(JustDoneCircle(setId: justDone.id))
                                  : you.proposedSet == null
                                  ? null
                                  : _spotlit(
                                      LiveSetCircle(
                                        workout: SectionWorkout.mine(wp),
                                        set: you.proposedSet!,
                                      ),
                                    ),
                              onEdit: ended || editBlock == null
                                  ? null
                                  : () => fromBar(
                                      context,
                                      (page) =>
                                          editExercise(page, wp, editBlock),
                                    ),
                              onBandTap:
                                  ended ||
                                      snapshot?.state !=
                                          WorkoutState.WORKOUT_STATE_RESTING
                                  ? null
                                  : () => fromBar(
                                      context,
                                      (page) => editRestNow(page, wp),
                                    ),
                              // Not while a set is still held in the banner: the
                              // first-time card waits until that set is behind you.
                              firstTime:
                                  !held &&
                                  you.proposedSet != null &&
                                  wp.firstTimeSetIds.contains(
                                    you.proposedSet!.id,
                                  ),
                              question: asking
                                  ? QuickQuestion(setId: wp.questionSetId)
                                  : howMany
                                  ? HowMany(setId: justDone.id)
                                  : told == null
                                  ? null
                                  : ToldNextTime(next: told),
                            ),
                          ),
                        ),
                        if (allDone && wp.workout?.endedAtMs == Int64.ZERO) ...[
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 56,
                            child: FilledButton(
                              onPressed: () =>
                                  fromBar(context, openSaveWorkout),
                              // In the band's own type, as big as its stage over
                              // it ("Nice"): the page's text, not the buttons'.
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  copy.workout.endWorkout,
                                  maxLines: 1,
                                  style: Theme.of(context).textTheme.bodyMedium!
                                      .copyWith(
                                        fontSize: t.size.headlineLg,
                                        fontWeight: t.weight.bold,
                                        height: 1,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.onPrimary,
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The timers' rows, each fading and growing in as it is added and
/// fading and shrinking away as it is removed.
class _FadingTimers extends StatefulWidget {
  final List<WorkoutTimer> timers;

  const _FadingTimers({required this.timers});

  @override
  State<_FadingTimers> createState() => _FadingTimersState();
}

class _FadingTimersState extends State<_FadingTimers> {
  /// What is shown: the timers, and those removed until they have faded.
  late List<WorkoutTimer> _shown = [...widget.timers];
  final _leaving = <int>{};

  @override
  void didUpdateWidget(_FadingTimers old) {
    super.didUpdateWidget(old);
    final now = {for (final w in widget.timers) w.id};
    for (final w in _shown) {
      if (!now.contains(w.id)) _leaving.add(w.id);
    }
    final shownIds = {for (final w in _shown) w.id};
    _shown = [
      ..._shown,
      for (final w in widget.timers)
        if (!shownIds.contains(w.id)) w,
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final w in _shown)
          TweenAnimationBuilder<double>(
            key: ValueKey(w.id),
            tween: Tween(begin: 0, end: _leaving.contains(w.id) ? 0 : 1),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            onEnd: () {
              if (!_leaving.contains(w.id) || !mounted) return;
              setState(() {
                _leaving.remove(w.id);
                _shown.removeWhere((s) => s.id == w.id);
              });
            },
            builder: (context, v, child) => ClipRect(
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: v,
                child: Opacity(opacity: v, child: child),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(bottom: _gap),
              child: TimerRow(timer: w),
            ),
          ),
      ],
    );
  }
}

/// Partner cards above yours: at most [_maxPartnersInView] in view, the rest
/// a scroll away. Built from the bottom, so the partner soonest to lift sits
/// against your card. The view is sized from a measured card.
class _PartnerStack extends StatefulWidget {
  final int count;
  final Widget Function(int index, Key? key) builder;

  const _PartnerStack({required this.count, required this.builder});

  @override
  State<_PartnerStack> createState() => _PartnerStackState();
}

class _PartnerStackState extends State<_PartnerStack> {
  final _firstCard = GlobalKey();
  double? _cardHeight;

  void _measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = _firstCard.currentContext?.findRenderObject() as RenderBox?;
      final height = box?.hasSize == true ? box!.size.height : null;
      if (height != null && height > 0 && height != _cardHeight) {
        setState(() => _cardHeight = height);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    _measure();
    final list = ListView.separated(
      reverse: true,
      shrinkWrap: true,
      // Only a stack taller than the view scrolls; otherwise a drag on a
      // box is the banner's, to tuck the partners away.
      physics: widget.count > _maxPartnersInView
          ? null
          : const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      itemCount: widget.count,
      separatorBuilder: (_, __) => const SizedBox(height: _gap),
      itemBuilder: (_, i) => widget.builder(i, i == 0 ? _firstCard : null),
    );
    final card = _cardHeight;
    if (widget.count <= _maxPartnersInView || card == null) return list;
    return SizedBox(
      height: _maxPartnersInView * card + (_maxPartnersInView - 1) * _gap,
      child: list,
    );
  }
}

/// While a timer's length is being typed, its child lifted over the
/// keyboard. Only this reads the keyboard's height, so the bar under it
/// isn't built again on each frame of the keyboard coming and going.
class _OverKeyboard extends StatelessWidget {
  final Widget child;

  const _OverKeyboard({required this.child});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
    valueListenable: context.read<WorkoutProvider>().timers.editing,
    child: child,
    builder: (context, editing, child) => Padding(
      padding: EdgeInsets.only(
        bottom: editing == null ? 0 : MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: child,
    ),
  );
}
