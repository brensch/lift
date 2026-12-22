import 'dart:async';

import 'package:material_ui/material_ui.dart';
import '../gen/copy.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/workout_provider.dart';
import '../services/account_sync.dart';
import '../widgets/update_required_banner.dart';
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
    // Turned away for being too old before the account was on this phone:
    // nothing will load until the app is updated, so it says so.
    if (UpdateRequiredBanner.stopsHome(context)) {
      return _Stopped(
        title: copy.updateRequired.title,
        body: copy.updateRequired.pageBody,
        below: Text(
          copy.updateRequired.present,
          style: TextStyle(fontSize: context.tokens.size.displayLg),
        ),
        button: copy.updateRequired.button,
        onPressed: UpdateRequiredBanner.openStore,
      );
    }
    final startupError = wp.home == null
        ? wp.lastLoadError ?? (outOfReach ? copy.errors.offline : null)
        : null;
    if (wp.home == null && startupError == null && !wp.hasActiveWorkout) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (startupError != null && !wp.hasActiveWorkout) {
      return _Stopped(
        title: copy.startup.failed,
        body: startupError,
        button: copy.startup.retry,
        onPressed: _retry,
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

/// In place of Home when there's none to show: what stopped it, and the one
/// thing to do about it.
class _Stopped extends StatelessWidget {
  final String title;
  final String body;
  final String button;
  final VoidCallback onPressed;

  /// Under the words, above the button.
  final Widget? below;

  const _Stopped({
    required this.title,
    required this.body,
    required this.button,
    required this.onPressed,
    this.below,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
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
                  title,
                  style: TextStyle(
                    fontSize: t.size.title,
                    fontWeight: t.weight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                Text(body, textAlign: TextAlign.center),
                if (below case final below?) ...[
                  const SizedBox(height: 16),
                  below,
                ],
                const SizedBox(height: 16),
                FilledButton(onPressed: onPressed, child: Text(button)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
