/// A gym bro's main lifts: each one's estimated max six months ago and now,
/// the way between, and the change. In the viewer's own unit.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/group.pb.dart';
import '../../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../../gen/workout/v1/workout.pb.dart' show Measure;
import '../../logic/gym_stats_text.dart';
import '../../logic/weight_units.dart';
import '../../theme/theme_spec.dart';
import '../sort_table.dart' show TrendLine;

const double _was = 60;
const double _is = 52;
const double _change = 64;

class LiftTable extends StatelessWidget {
  final List<LiftGain> lifts;

  /// They started too lately for six months ago to be a time.
  final bool sinceStart;
  final WeightUnit unit;

  const LiftTable({
    super.key,
    required this.lifts,
    required this.sinceStart,
    required this.unit,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.gymBro;
    if (lifts.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          c.liftsNone,
          style: TextStyle(color: t.muted, fontSize: t.size.body),
        ),
      );
    }
    final head = TextStyle(
      fontSize: t.size.caption,
      fontWeight: t.weight.heavy,
      color: t.muted,
    );
    return Column(
      children: [
        _row(
          context,
          height: 32,
          name: Text(c.lift, style: head.copyWith(color: t.text)),
          cells: [
            Text(sinceStart ? c.atStart : c.ago, style: head),
            Text(c.max, style: head),
            Text(c.change, style: head),
          ],
        ),
        for (final (i, lift) in lifts.indexed)
          _lift(context, lift, last: i == lifts.length - 1),
      ],
    );
  }

  Widget _lift(BuildContext context, LiftGain lift, {required bool last}) {
    final t = context.tokens;
    final cell = TextStyle(
      fontSize: t.size.body,
      color: t.text,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final counted = _countedIn(lift);
    String value(double max) => counted != null
        ? '${max.round()}'
        : '${displayWeightFromPounds(max, unit).round()}';
    return _row(
      context,
      height: 42,
      // What comes next is ruled off by itself.
      under: !last,
      name: Text.rich(
        TextSpan(
          text: lift.name,
          children: [
            if (counted != null)
              TextSpan(
                text: ' $counted',
                style: TextStyle(color: t.muted),
              ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: cell,
      ),
      trend: TrendLine([
        for (final (i, max) in lift.trend.indexed) (i.toDouble(), max),
      ]),
      cells: [
        Text(value(lift.fromMax), style: cell.copyWith(color: t.muted)),
        Text(value(lift.max), style: cell.copyWith(fontWeight: t.weight.bold)),
        Text(
          percentText(lift.percent),
          style: cell.copyWith(
            color: lift.percent.round() > 0 ? better(t) : t.muted,
          ),
        ),
      ],
    );
  }

  Widget _row(
    BuildContext context, {
    required double height,
    bool under = true,
    required Widget name,
    Widget? trend,
    required List<Widget> cells,
  }) => Container(
    constraints: BoxConstraints(minHeight: height),
    padding: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      border: RowLines(context.tokens.hairline, under: under),
    ),
    child: Row(
      children: [
        Expanded(child: name),
        const SizedBox(width: 8),
        SizedBox(width: 36, height: 20, child: trend),
        for (final (i, cell) in cells.indexed)
          SizedBox(
            width: const [_was, _is, _change][i],
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: cell,
            ),
          ),
      ],
    ),
  );

  /// What a lift without a weight is counted in; null for one with.
  String? _countedIn(LiftGain lift) => switch (lift.measure) {
    Measure.MEASURE_SECONDS => copy.gymBro.unitSeconds,
    Measure.MEASURE_METRES => copy.gymBro.unitMetres,
    _ => lift.bodyweight ? copy.gymBro.unitReps : null,
  };
}

/// The colour of a number that got better: the app's orange, dark enough to
/// read as text on the page.
Color better(ThemeSpec t) => Color.lerp(t.primary, t.text, 0.25)!;
