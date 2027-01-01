/// Supporting panels for the workout screen: the missing-HR notice, the
/// first row, the add-exercise row.
library;

import '../../widgets/common/fitted_title.dart';
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/last_change.dart';
import 'package:material_ui/material_ui.dart';
import '../../theme/theme_spec.dart';
import '../../theme/app_icons.dart';
import '../../widgets/menu_button.dart';
import '../../widgets/multiplayer_button.dart';

class NoHeartRateMonitor extends StatelessWidget {
  const NoHeartRateMonitor({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.watch, size: 52, color: colorScheme.tertiary),
            const SizedBox(height: 18),
            Text(
              copy.workoutPage.noHeartRate,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: context.tokens.size.subtitle,
                fontWeight: context.tokens.weight.heavy,
                color: colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              copy.workoutPage.noHeartRateBody,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: context.tokens.size.body,
                height: 1.45,
                fontWeight: context.tokens.weight.bold,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Session strip (top block: workout name + a single slim progress bar) ────

/// The live workout's first row, in place of a banner: the workout's name,
/// the multiplayer button, the menu.
class WorkoutRow extends StatelessWidget {
  final String title;

  const WorkoutRow({super.key, required this.title});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      // Room above and below the buttons: the count on the multiplayer
      // button stands over its corner.
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: FittedTitle(
              title,
              style: TextStyle(fontWeight: t.weight.heavy, color: t.text),
              // No taller than the buttons beside it.
              sizes: [
                (t.size.title, 1),
                (t.size.subtitle, 1),
                (t.size.body, 2),
                (t.size.small, 2),
              ],
            ),
          ),
          const MultiplayerButton(),
          const MenuButton(showCount: false),
        ],
      ),
    );
  }
}

/// A figure in a box that opens a page: bordered, so it reads as something
/// to tap. The workout's heart rate (opens Heart) and
/// clock (opens Log), side by side over the status box.
class OpenBox extends StatelessWidget {
  final String tooltip;
  final VoidCallback onTap;
  final List<Widget> children;

  const OpenBox({
    super.key,
    required this.tooltip,
    required this.onTap,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: t.panel,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: t.outline.withValues(alpha: 0.5)),
          borderRadius: t.brMd,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }
}

class AddExerciseRow extends StatelessWidget {
  final VoidCallback onTap;

  const AddExerciseRow({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => _QuietRow(
    icon: AppIcons.add,
    label: copy.workoutPage.addExercise,
    onTap: onTap,
  );
}

/// The last change made to the workout, to take back: "Undo: Squat sets and
/// reps". Under Add exercise while it can be, whatever has been done since.
class UndoRow extends StatelessWidget {
  final LastChange change;
  final VoidCallback onTap;

  const UndoRow(this.change, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => _QuietRow(
    icon: AppIcons.undo,
    label: copy.liveEdit.undo.replaceAll('{what}', lastChangeWords(change)),
    onTap: onTap,
  );
}

class _QuietRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _QuietRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          children: [
            Icon(icon, size: t.size.title, color: t.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: t.size.bodyLg,
                  fontWeight: t.weight.bold,
                  color: t.muted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
