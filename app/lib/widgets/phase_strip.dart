/// The programme's phases as a strip: each a segment as wide as its weeks,
/// the one running marked, and where it is in words under it.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart' show PhaseStatus;
import '../theme/theme_spec.dart';

/// Where the phases are, in words: "Strength · week 2 of 3", or for a
/// deload now, "Deload · week 1 of 1, then Volume".
String phaseLine(PhaseStatus status) {
  final p = copy.phases;
  final line = p.line
      .replaceAll('{phase}', status.name)
      .replaceAll('{week}', '${status.week}')
      .replaceAll('{weeks}', '${status.weeks}');
  return status.detour && status.nextName.isNotEmpty
      ? p.lineThen
            .replaceAll('{line}', line)
            .replaceAll('{next}', status.nextName)
      : line;
}

class PhaseStrip extends StatelessWidget {
  /// Each phase: its id, name and weeks, in order.
  final List<(String, String, int)> phases;

  /// Where they are; null when they haven't started.
  final PhaseStatus? status;

  const PhaseStrip({super.key, required this.phases, this.status});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final running = status != null && !status!.detour ? status!.phaseId : null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              for (final (id, name, weeks) in phases)
                Expanded(
                  flex: weeks,
                  child: Container(
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: id == running ? t.primary : t.surfaceHigh,
                      borderRadius: BorderRadius.circular(t.radiusSm),
                    ),
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: TextStyle(
                        fontSize: t.size.small,
                        fontWeight: t.weight.bold,
                        color: id == running ? t.onPrimary : t.text,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (status != null) ...[
            const SizedBox(height: 6),
            Text(
              phaseLine(status!),
              style: TextStyle(fontSize: t.size.small, color: t.muted),
            ),
          ],
        ],
      ),
    );
  }
}
