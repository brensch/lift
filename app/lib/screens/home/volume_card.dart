/// The weekly volume card: each muscle against its target band, and how
/// recovered it is.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercises.dart';
import '../../theme/theme_spec.dart';

/// The weekly volume card: one row per muscle, its weekly volume (the bar
/// against its target band) and its freshness (the hours until it has
/// recovered).
///
/// [proportional] draws shares instead (the Manage sheet's lap of the
/// rotation, which is not a week): each bar against the most-trained muscle's,
/// with no band, no tick, no set count and no recovery chip.
class VolumeCard extends StatelessWidget {
  final List<MuscleVolume> volume;
  final List<MuscleRecoveryStatus> recovery;

  /// Bars as shares of the largest, not against the weekly target.
  final bool proportional;

  /// In a panel of its own; false where a section already holds it.
  final bool boxed;

  /// The muscle picked out, boxed; and what a tap on a muscle does (none:
  /// the cells don't take taps).
  final String? selected;
  final ValueChanged<String>? onTap;

  const VolumeCard({
    super.key,
    required this.volume,
    required this.recovery,
    this.proportional = false,
    this.boxed = true,
    this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (volume.isEmpty) return const SizedBox.shrink();
    final recoveryByMuscle = <String, MuscleRecoveryStatus>{
      for (final entry in recovery) entry.key: entry,
    };
    final most = volume.fold<double>(
      0,
      (most, v) => v.completedSets7d > most ? v.completedSets7d : most,
    );
    return Container(
      padding: boxed ? const EdgeInsets.fromLTRB(14, 12, 14, 10) : null,
      decoration: boxed
          ? BoxDecoration(
              borderRadius: context.tokens.brMd,
              border: Border.all(color: cs.outline.withValues(alpha: 0.5)),
              color: context.tokens.panel,
            )
          : null,
      child: _MuscleGrid(
        cells: [
          for (final entry in volume)
            _Pickable(
              picked: entry.key == selected,
              onTap: onTap == null ? null : () => onTap!(entry.key),
              child: proportional
                  ? _ShareCell(entry: entry, most: most)
                  : _WeekCell(
                      entry: entry,
                      recovery: recoveryByMuscle[entry.key],
                    ),
            ),
        ],
      ),
    );
  }
}

/// A muscle's cell, taking taps when [onTap] is given, boxed in the
/// primary colour while [picked]. The box is always there, clear when not
/// picked, so picking moves nothing.
class _Pickable extends StatelessWidget {
  final bool picked;
  final VoidCallback? onTap;
  final Widget child;

  const _Pickable({
    required this.picked,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (onTap == null) return child;
    final t = context.tokens;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: t.brXs,
          border: Border.all(
            color: picked ? t.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: child,
      ),
    );
  }
}

class _WeekCell extends StatelessWidget {
  final MuscleVolume entry;
  final MuscleRecoveryStatus? recovery;

  const _WeekCell({required this.entry, required this.recovery});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final sets = entry.completedSets7d;
    final low = entry.targetLow.toDouble();
    final high = entry.targetHigh.toDouble();
    // 24 sets across, or more for a muscle the program aims higher at, so
    // its band still fits with room past it.
    final trackMax = high * 1.2 > 24 ? high * 1.2 : 24.0;
    final inBand = sets >= low && sets <= high;
    final over = sets > high;
    final fill = over
        ? t.overdue
        : inBand
        ? t.ready
        : t.outline;
    final recovering = recovery != null && !recovery!.recovered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The name, and at the right the hours it is still recovering.
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Expanded(
              child: Text(
                muscleShort(entry.key),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.bold,
                  color: cs.onSurface,
                ),
              ),
            ),
            if (recovering)
              Text(
                '${recovery!.hoursRemaining}h',
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.small,
                    fontWeight: t.weight.heavy,
                    color: t.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 5,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                      borderRadius: t.brXs,
                    ),
                  ),
                  // The target band, tinted.
                  Positioned(
                    left: width * (low / trackMax),
                    width: width * ((high - low) / trackMax),
                    top: 0,
                    bottom: 0,
                    child: ColoredBox(color: t.ready.withValues(alpha: 0.10)),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: width * (sets / trackMax).clamp(0.0, 1.0),
                    child: Container(
                      decoration: BoxDecoration(
                        color: fill,
                        borderRadius: t.brXs,
                      ),
                    ),
                  ),
                  // Tick at the band floor.
                  Positioned(
                    left: width * (low / trackMax) - 1,
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: 2,
                      color: cs.onSurface.withValues(alpha: 0.28),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// The muscles three to a row, each a small name over a thin bar.
class _MuscleGrid extends StatelessWidget {
  final List<Widget> cells;

  const _MuscleGrid({required this.cells});

  static const _perRow = 3;
  static const _gap = 14.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - _gap * (_perRow - 1)) / _perRow;
        return Wrap(
          spacing: _gap,
          runSpacing: 8,
          children: [
            for (final cell in cells) SizedBox(width: width, child: cell),
          ],
        );
      },
    );
  }
}

/// One muscle's share of the most-trained one's sets ([most]): its name
/// and a bar. Nothing else.
class _ShareCell extends StatelessWidget {
  final MuscleVolume entry;
  final double most;

  const _ShareCell({required this.entry, required this.most});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final share = most > 0
        ? (entry.completedSets7d / most).clamp(0.0, 1.0)
        : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          muscleShort(entry.key),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: t.size.small,
            fontWeight: t.weight.bold,
            color: cs.onSurface,
          ),
        ),
        const SizedBox(height: 3),
        SizedBox(
          height: 4,
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                  borderRadius: t.brXs,
                ),
              ),
              FractionallySizedBox(
                widthFactor: share,
                child: Container(
                  decoration: BoxDecoration(
                    color: t.muted,
                    borderRadius: t.brXs,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
