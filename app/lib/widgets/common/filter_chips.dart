/// A row of chips that narrow a list, one lit at a time in each kind; a tap
/// on a lit one puts it out.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pbenum.dart';
import '../../logic/exercises.dart' show MuscleCatalog;
import '../../theme/theme_spec.dart';

/// The chips, side by side, scrolling past the edge.
class FilterChips extends StatelessWidget {
  final List<Widget> children;

  /// Under the chips: less over a line of words than over a rule.
  final double below;

  const FilterChips({super.key, required this.children, this.below = 4});

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: EdgeInsets.fromLTRB(16, 10, 10, below),
    child: Row(children: children),
  );
}

class FilterChipBox extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback onTap;

  const FilterChipBox({
    super.key,
    required this.label,
    required this.on,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: on ? t.text : Colors.transparent,
              borderRadius: t.brSm,
              border: Border.all(color: on ? t.text : t.hairline),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: on ? Theme.of(context).colorScheme.surface : t.muted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Between two kinds of chip.
class FilterDivider extends StatelessWidget {
  const FilterDivider({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 20,
    margin: const EdgeInsets.only(right: 6),
    color: context.tokens.hairline,
  );
}

/// A chip for each thing an exercise is loaded by, [chosen] lit.
List<Widget> equipmentChips({
  required EquipmentKind? chosen,
  required ValueChanged<EquipmentKind> onTap,
  required String keyPrefix,
}) {
  final n = copy.exerciseEditor.equipmentNames;
  return [
    for (final (kind, key, label) in [
      (EquipmentKind.EQUIPMENT_KIND_BARBELL, 'barbell', n.barbell),
      (EquipmentKind.EQUIPMENT_KIND_DUMBBELL, 'dumbbell', n.dumbbell),
      (EquipmentKind.EQUIPMENT_KIND_MACHINE, 'machine', n.machine),
      (EquipmentKind.EQUIPMENT_KIND_CABLE, 'cable', n.cable),
      (EquipmentKind.EQUIPMENT_KIND_BODYWEIGHT, 'bodyweight', n.bodyweight),
      // Nothing is loaded by one until the exercises are.
      if (MuscleCatalog.small) ...[
        (EquipmentKind.EQUIPMENT_KIND_KETTLEBELL, 'kettlebell', n.kettlebell),
        (EquipmentKind.EQUIPMENT_KIND_BAND, 'band', n.band),
        (EquipmentKind.EQUIPMENT_KIND_OTHER, 'other', n.other),
      ],
    ])
      FilterChipBox(
        key: ValueKey('$keyPrefix-$key'),
        label: label,
        on: chosen == kind,
        onTap: () => onTap(kind),
      ),
  ];
}
