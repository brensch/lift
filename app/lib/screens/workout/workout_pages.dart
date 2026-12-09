/// The live workout's side pages, opened from the boxes over the status
/// box and left with back: the log of sets done, the clock, and heart rate. Pages of the shell like the menu's, so the status
/// box stays under them.
library;

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/multiplayer_provider.dart';
import '../../providers/workout_provider.dart';
import '../../services/wearable_bridge_service.dart';
import '../../theme/app_icons.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/heart_rate/heart_rate_chart.dart';
import '../../widgets/set_log.dart';
import '../completed_workout_screen.dart' show CompletedWorkoutData;
import 'note_page.dart';
import 'workout_clock_page.dart';
import 'workout_panels.dart';

/// Push the workout page at [path] over the workout, unless it is already
/// the page on show (the boxes that open them are under every page). From
/// another of these pages it takes that one's place, so back is always the
/// workout and they never pile up (each still counting under the others).
/// The tutorial's sandbox is outside the router: there [page] is pushed as
/// it is.
void _open(BuildContext context, String path, Widget page) {
  final String current;
  try {
    current = GoRouterState.of(context).uri.path;
  } on GoError {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    return;
  }
  if (current == path) return;
  if (_workoutPages.contains(current)) {
    context.pushReplacement(path);
  } else {
    context.push(path);
  }
}

const _workoutPages = {'/workout/log', '/workout/clock', '/workout/heart'};

/// The log of sets done: the status box stays under it.
void openWorkoutLog(BuildContext context) =>
    _open(context, '/workout/log', const WorkoutLogPage());

/// The clock: the stage in big numbers, where the time went, and timers.
void openWorkoutClock(BuildContext context) =>
    _open(context, '/workout/clock', const WorkoutClockPage());

/// Heart rate: the status box stays under it.
void openWorkoutHeart(BuildContext context) =>
    _open(context, '/workout/heart', const WorkoutHeartPage());

/// Every set done this workout, yours and your session partners', newest
/// first; yours can be deleted while the workout is open.
class WorkoutLogPage extends StatelessWidget {
  const WorkoutLogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final mp = context.watch<MultiplayerProvider>();
    final auth = context.watch<AuthProvider>();
    final workout = wp.workout;

    final proposed = <ProposedSet>[...wp.proposedSets];
    final completed = <CompletedSet>[...wp.completedSets];
    final ownerEmojis = <String, String>{
      if (workout != null)
        workout.id: normalizedProfileEmoji(auth.profileEmoji),
    };
    if (mp.isInSession) {
      for (final participant in mp.participants) {
        proposed.addAll(participant.proposedSets);
        completed.addAll(participant.completedSets);
        if (participant.activeWorkoutId.isNotEmpty) {
          ownerEmojis[participant.activeWorkoutId] = normalizedProfileEmoji(
            participant.user.profileEmoji,
          );
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.workoutPage.tabLog)),
      body: SafeArea(
        top: false,
        child: SetLog(
          proposedSets: proposed,
          completedSets: completed,
          // The workout gone (ended from the watch while this was open):
          // nothing left to delete from.
          onDelete: workout == null || wp.isWorkoutEnded
              ? null
              : (id) => wp.deleteCompletedSet(id),
          deletableWorkoutId: workout?.id,
          workoutOwnerEmojis: ownerEmojis,
          notes: workout?.notes ?? const [],
          // On the note page, about the set swiped (or the workout), or
          // the note tapped to change; back here once submitted.
          onWriteNote: workout == null || wp.isWorkoutEnded
              ? null
              : (note, setId) => openNotePage(context, (
                  setId: setId,
                  note: note,
                  fromLog: true,
                )),
          onDeleteNote: workout == null || wp.isWorkoutEnded
              ? null
              : (note) => wp.writeNote('', noteId: note.id, setId: note.setId),
          stickyHeader: true,
        ),
      ),
    );
  }
}

/// Heart rate over the workout, or how to get one when nothing sends it.
class WorkoutHeartPage extends StatelessWidget {
  const WorkoutHeartPage({super.key});

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final workout = wp.workout;
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.workoutPage.tabHeart)),
      body: SafeArea(
        top: false,
        child: workout == null || wp.wearHeartRateSamples.isEmpty
            ? const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  NoHeartRateMonitor(),
                  SizedBox(height: 20),
                  OpenWatchButton(),
                ],
              )
            : ListView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(0, 16, 0, 24),
                children: [
                  // The figures' grid edge to edge, the rest in margins.
                  HeartRateChart(
                    heartRateSamples: wp.wearHeartRateSamples,
                    completedSets: wp.completedSets,
                    workoutStartedAtMs: workout.startedAtMs,
                    now: wp.now,
                    stateSnapshot: wp.stateSnapshot,
                    inset: 16,
                    // Still here with a heart rate showing (the watch app
                    // may be closed while the last readings are on the
                    // chart): beside the reading, as its icon alone.
                    headerAction: const OpenWatchButton(compact: true),
                  ),
                ],
              ),
      ),
    );
  }
}

/// A finished workout's log, opened from its summary with the workout it
/// already holds: every set it did and its notes, as the live log has them,
/// to read.
class PastWorkoutLogPage extends StatelessWidget {
  final CompletedWorkoutData? loaded;

  const PastWorkoutLogPage({super.key, required this.loaded});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final response = loaded?.response;
    final workout = response?.workout;
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.workoutPage.tabLog)),
      body: SafeArea(
        top: false,
        child: SetLog(
          proposedSets: response?.proposedSets ?? const [],
          completedSets: response?.completedSets ?? const [],
          onDelete: null,
          workoutOwnerEmojis: {
            if (workout != null)
              workout.id: normalizedProfileEmoji(auth.profileEmoji),
          },
          notes: workout?.notes ?? const [],
          stickyHeader: true,
        ),
      ),
    );
  }
}

/// A finished workout's heart rate, opened from its summary: the whole
/// chart, to pan and zoom, with where each set and rest fell.
class PastWorkoutHeartPage extends StatelessWidget {
  final CompletedWorkoutData? loaded;

  const PastWorkoutHeartPage({super.key, required this.loaded});

  @override
  Widget build(BuildContext context) {
    final data = loaded;
    final workout = data?.response.workout;
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.workoutPage.tabHeart)),
      body: SafeArea(
        top: false,
        child: data == null || workout == null || data.heartRate.isEmpty
            ? const Center(child: NoHeartRateMonitor())
            : ListView(
                physics: const ClampingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(0, 16, 0, 24),
                children: [
                  HeartRateChart(
                    heartRateSamples: data.heartRate,
                    completedSets: [
                      for (final c in data.response.completedSets)
                        if (c.workoutId == workout.id) c,
                    ],
                    workoutStartedAtMs: workout.startedAtMs,
                    now: DateTime.fromMillisecondsSinceEpoch(
                      workout.endedAtMs.toInt(),
                    ),
                    followLiveClock: false,
                    inset: 16,
                  ),
                ],
              ),
      ),
    );
  }
}

/// Asks the watch to open its app (the phone asks once when a workout
/// starts; this is for when that was missed, or the watch app was closed).
/// Not there at all without a paired watch that has the app.
class OpenWatchButton extends StatefulWidget {
  /// The watch icon alone in a small box (the label is its tooltip), for
  /// beside the reading; else the icon and the words.
  final bool compact;

  const OpenWatchButton({super.key, this.compact = false});

  @override
  State<OpenWatchButton> createState() => _OpenWatchButtonState();
}

class _OpenWatchButtonState extends State<OpenWatchButton> {
  late final Future<bool> _available = context
      .read<WearableBridgeService>()
      .isWatchAppAvailable();
  bool _asking = false;

  Future<void> _open() async {
    setState(() => _asking = true);
    try {
      await context.read<WearableBridgeService>().openWatchApp();
    } catch (e) {
      debugPrint('Opening the watch app failed: $e');
    } finally {
      if (mounted) setState(() => _asking = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: _available,
    builder: (context, available) => available.data != true
        ? const SizedBox.shrink()
        : widget.compact
        ? IconButton.outlined(
            onPressed: _asking ? null : _open,
            visualDensity: VisualDensity.compact,
            tooltip: copy.workoutPage.openWatchShort,
            icon: const Icon(AppIcons.watch),
          )
        : OutlinedButton.icon(
            onPressed: _asking ? null : _open,
            icon: const Icon(AppIcons.watch),
            label: Text(copy.workoutPage.openWatch),
          ),
  );
}
