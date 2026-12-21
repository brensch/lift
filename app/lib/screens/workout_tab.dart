import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../gen/copy.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/workout_provider.dart';
import '../services/account_sync.dart';
import '../widgets/launch_curtain.dart';
import 'home/home_screen.dart';
import 'workout/workout_screen.dart';
import '../theme/theme_spec.dart';

class WorkoutTab extends StatefulWidget {
  const WorkoutTab({super.key});

  @override
  State<WorkoutTab> createState() => _WorkoutTabState();
}

class _WorkoutTabState extends State<WorkoutTab> {
  /// The app shell opens and loads the account; this only retries.
  void _retry() {
    final wp = context.read<WorkoutProvider>();
    final retry = wp.onRetryStartup;
    if (retry != null) {
      unawaited(retry());
      return;
    }
    final userId = context.read<AuthProvider>().userId;
    if (userId != null) wp.loadActiveWorkout(userId);
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();

    // Until the first load has answered there is nothing to show.
    final outOfReach = context.select<AccountSync?, bool>(
      (sync) => sync?.outOfReach ?? false,
    );
    final startupError = wp.home == null
        ? wp.lastLoadError ?? (outOfReach ? copy.errors.offline : null)
        : null;
    if (wp.home == null && startupError == null && !wp.hasActiveWorkout) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    // Home, the workout or what went wrong: the launch curtain can go.
    LaunchCurtain.ready();

    if (startupError != null && !wp.hasActiveWorkout) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    copy.startup.failed,
                    style: TextStyle(
                      fontSize: context.tokens.size.title,
                      fontWeight: context.tokens.weight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(startupError, textAlign: TextAlign.center),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _retry,
                    child: Text(copy.startup.retry),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // The shell has no bar: this page runs to the top of the screen and
    // keeps clear of the system's status bar itself.
    return SafeArea(
      bottom: false,
      child: wp.hasActiveWorkout
          ? const WorkoutScreen()
          : const Column(
              children: [
                HomeHeader(),
                Expanded(child: HomeScreen()),
              ],
            ),
    );
  }
}
