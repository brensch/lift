import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/settings.pb.dart' show WeightUnit;
import '../logic/plate_calculator.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import '../theme/theme_spec.dart';

/// Each plate size once, heaviest first; one loaded more than once says how
/// many: "45×2", "35", "5".
List<String> _platesCounted(List<double> plates) {
  final parts = <String>[];
  for (var i = 0; i < plates.length;) {
    var n = 1;
    while (i + n < plates.length && plates[i + n] == plates[i]) {
      n++;
    }
    parts.add(n > 1 ? '${plateLabel(plates[i])}×$n' : plateLabel(plates[i]));
    i += n;
  }
  return parts;
}

/// What the plates leave out of [weight] on each side, said: "0.65
/// (custom)". Null when they make it. All in [unit].
String? _custom(double weight, WeightUnit unit, {required double bar}) {
  final left = plateRemainder(weight, unit, bar: bar);
  if (left == 0) return null;
  return copy.plates.custom.replaceAll('{weight}', plateLabel(left));
}

/// The load at [weightLb] (stored pounds) beside its weight: the end of the
/// bar with its plates, then the plates for each side as a list, one size
/// to a line, hard against the right. Its size never changes with the load
/// (room for the bar's fullest end and [lines] lines of the list), so
/// nothing around it moves as a slider runs through the weights. Under the
/// bar it is a fixed barbell: its solid end, and "Fixed". What the plates
/// don't make of a weight typed in is on the last line, "0.65 (custom)".
class PlateSummary extends StatelessWidget {
  final double weightLb;

  /// The lines the list has room for. A load with more sizes than that
  /// puts the lightest ones together on the last line.
  static const lines = 4;
  static const double _lineHeight = 20;
  static const double height = lines * _lineHeight;
  static const double _barWidth = 120, _gap = 12, _listWidth = 52;
  static const double width = _barWidth + _gap + _listWidth;

  /// How much of its width, from the right, is the list and the gap by it.
  static const double listShare = (_gap + _listWidth) / width;

  const PlateSummary({super.key, required this.weightLb});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final SettingsProvider(weightUnit: unit, barWeight: bar) = context
        .watch<SettingsProvider>();
    final weight = displayWeightFromPounds(weightLb, unit);
    final plates = calcPlatesPerSide(weight, unit, bar: bar);
    var sizes = isFixedBar(weight, bar: bar)
        ? [copy.workout.fixedBar]
        : plates.isEmpty
        ? [copy.workout.emptyBar]
        : _platesCounted(plates);
    final custom = _custom(weight, unit, bar: bar);
    final room = custom == null ? lines : lines - 1;
    if (sizes.length > room) {
      sizes = [...sizes.take(room - 1), sizes.skip(room - 1).join(' · ')];
    }
    Widget line(String text) => SizedBox(
      height: _lineHeight,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
        style: t.mono(
          TextStyle(
            fontSize: t.size.body,
            fontWeight: t.weight.bold,
            color: t.text,
            height: 1.2,
          ),
        ),
      ),
    );
    final load = SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The bar's end, in a slot as wide as its fullest: it grows
          // towards the list, not into the weight.
          SizedBox(
            width: _barWidth,
            child: ClipRect(
              child: Align(
                alignment: Alignment.centerRight,
                // Clear of the last line, so it never moves for one.
                child: HalfBarbell(weightLb: weightLb, height: 46),
              ),
            ),
          ),
          const SizedBox(width: _gap),
          SizedBox(
            width: _listWidth,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final size in sizes) line(size),
                if (custom != null) const SizedBox(height: _lineHeight),
              ],
            ),
          ),
        ],
      ),
    );
    if (custom == null) return load;
    return Stack(
      alignment: Alignment.bottomRight,
      children: [load, line(custom)],
    );
  }
}

/// A dumbbell lift's load beside its weight, which is one dumbbell's: a
/// dumbbell drawn, then for a pair that the weight is each dumbbell's and
/// the two together, or that it is one dumbbell. As tall as
/// [PlateSummary], so the picker is the same size either way.
class DumbbellSummary extends StatelessWidget {
  /// One dumbbell's weight (stored pounds).
  final double weightLb;
  final Dumbbells dumbbells;

  const DumbbellSummary({
    super.key,
    required this.weightLb,
    required this.dumbbells,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final c = copy.weightPicker;
    final pair = dumbbells == Dumbbells.pair;
    // Words in the body face; figures in them mono (`figuresIn`).
    TextStyle style(Color color) => TextStyle(
      fontSize: t.size.body,
      fontWeight: t.weight.bold,
      color: color,
      height: 1.2,
    );
    return SizedBox(
      height: PlateSummary.height,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          const DumbbellShape(),
          const SizedBox(height: 6),
          Text(pair ? c.eachDumbbell : c.oneDumbbell, style: style(t.muted)),
          if (pair)
            Text.rich(
              t.figuresIn(
                c.dumbbellTotal.replaceAll(
                  '{total}',
                  formatWeight(weightLb * 2, unit, includeUnit: true),
                ),
                style(t.text),
              ),
            ),
        ],
      ),
    );
  }
}

/// The plate calculator for [weightLb] (stored pounds): the whole bar as it
/// is loaded, on the light backdrop from edge to edge, and under it the
/// plates for each side in loading order, then what they don't make of a
/// weight typed in. Under the bar, a fixed barbell.
class PlateBand extends StatelessWidget {
  final double weightLb;

  const PlateBand({super.key, required this.weightLb});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final settings = context.watch<SettingsProvider>();
    final unit = settings.weightUnit;
    final bar = settings.barWeight;
    final weight = displayWeightFromPounds(weightLb, unit);
    final plates = calcPlatesPerSide(weight, unit, bar: bar);
    final fixed = isFixedBar(weight, bar: bar);
    final custom = _custom(weight, unit, bar: bar);
    // One line always, shrunk to fit.
    Widget line(String text) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text.rich(
        t.figuresIn(
          text,
          TextStyle(
            fontSize: t.size.body,
            fontWeight: t.weight.bold,
            color: t.muted,
          ),
        ),
        maxLines: 1,
        softWrap: false,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 96,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: t.lightBackdrop,
            border: Border.symmetric(horizontal: BorderSide(color: t.outline)),
          ),
          child: InLight(
            child: FittedBox(
              child: fixed
                  ? _FixedBarbell(size: fixedBarSize(weight, unit))
                  : BigBarbell(
                      plates: plates,
                      colorOf: settings.plateColor,
                      heaviest: standardPlates(unit).first,
                    ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Column(
            children: [
              line(
                fixed
                    ? copy.plates.fixedBar
                    : plates.isEmpty
                    ? copy.workout.emptyBar
                    : '${plates.map(plateLabel).join(' · ')}  '
                          '${copy.plates.eachSide}',
              ),
              if (custom != null) line(custom),
            ],
          ),
        ),
      ],
    );
  }
}

/// A barbell drawn the way it looks loaded: the sleeve through the middle,
/// plates out from the collars, each as tall and thick as its weight makes
/// it relative to the heaviest plate.
class BigBarbell extends StatelessWidget {
  final List<double> plates;
  final Color Function(double plate) colorOf;
  final double heaviest;

  const BigBarbell({
    super.key,
    required this.plates,
    required this.colorOf,
    required this.heaviest,
  });

  static const double _fullHeight = 120;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    Widget plate(double p) {
      final f = (p / heaviest).clamp(0.0, 1.0);
      return Container(
        width: 8 + 12 * f,
        height: _fullHeight * (0.32 + 0.68 * f),
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: colorOf(p),
          border: Border.all(color: t.plateEdge),
        ),
      );
    }

    final sleeve = Container(width: 24, height: 8, color: t.sleeveSteel);
    return SizedBox(
      height: _fullHeight,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          sleeve,
          for (final p in plates.reversed) plate(p),
          // Collar, then the bar between the hands.
          Container(width: 10, height: 22, color: t.collarSteel),
          Container(width: 70, height: 6, color: t.muted),
          Container(width: 10, height: 22, color: t.collarSteel),
          for (final p in plates) plate(p),
          sleeve,
        ],
      ),
    );
  }
}

/// One solid steel end of a fixed barbell, [height] the tallest a fixed
/// bar's end is drawn: bigger as the bar is heavier ([size], 0 to 1, from
/// [fixedBarSize]).
class FixedBarEnd extends StatelessWidget {
  final double size;
  final double height;

  /// Drawn in this one colour (a share sticker's) instead of steel.
  final Color? solid;

  const FixedBarEnd({
    super.key,
    required this.size,
    required this.height,
    this.solid,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: height * (0.13 + 0.07 * size),
      height: height * (0.4 + 0.22 * size),
      decoration: BoxDecoration(
        color: solid ?? t.collarSteel,
        borderRadius: t.brXs,
      ),
    );
  }
}

/// A whole fixed barbell, as big as [BigBarbell] draws a loaded one: a
/// solid end each side of the bar.
class _FixedBarbell extends StatelessWidget {
  final double size;

  const _FixedBarbell({required this.size});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final end = FixedBarEnd(size: size, height: BigBarbell._fullHeight);
    return SizedBox(
      height: BigBarbell._fullHeight,
      width: 300,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          end,
          Container(width: 150, height: 6, color: t.muted),
          end,
        ],
      ),
    );
  }
}

/// One end of the bar loaded for [weightLb] (stored pounds), as the app's
/// icon draws it: the plates stepping up from the lightest at the sleeve's
/// end to the heaviest against the collar, then the bar running on. Half a
/// barbell is all there is to load: the other end is the same. It sits
/// straight on whatever is behind it, with no box of its own. Under the
/// bar it is a fixed barbell's solid end.
class HalfBarbell extends StatelessWidget {
  final double weightLb;

  /// How tall the heaviest plate there is stands.
  final double height;

  /// Drawn the other way round: the bar running off to the left, the
  /// plates stepping down to the right.
  final bool mirrored;

  /// Past four plates, draw each thinner (down to half), so a heavy bar
  /// leaves room for what is beside it. The height never changes.
  final bool squeeze;

  /// Every part in this one colour (a share sticker's white), the plates
  /// told apart by the hair between them; null for the plates' own colours
  /// and steel.
  final Color? solid;

  const HalfBarbell({
    super.key,
    required this.weightLb,
    this.height = 40,
    this.mirrored = false,
    this.squeeze = false,
    this.solid,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Rebuilds when the unit or the plate colours change.
    final settings = context.watch<SettingsProvider>();
    final unit = settings.weightUnit;
    final bar = settings.barWeight;
    final plates = calcPlatesPerSide(
      displayWeightFromPounds(weightLb, unit),
      unit,
      bar: bar,
    );
    final heaviest = standardPlates(unit).first;
    final steel = height * 0.07;
    final weight = displayWeightFromPounds(weightLb, unit);
    if (isFixedBar(weight, bar: bar)) {
      // A fixed barbell: its solid end, then the bar.
      final parts = <Widget>[
        FixedBarEnd(
          size: fixedBarSize(weight, unit),
          height: height,
          solid: solid,
        ),
        Container(
          width: height * 0.52,
          height: steel,
          color: solid ?? t.barSteel,
        ),
      ];
      return SizedBox(
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: mirrored ? parts.reversed.toList() : parts,
        ),
      );
    }
    final parts = <Widget>[
      // The sleeve's end, past the last plate.
      Container(
        width: height * 0.22,
        height: steel,
        color: solid ?? t.barSteel,
      ),
      // Lightest outermost, as they go on: each as tall and as thick as
      // its weight makes it beside the heaviest plate.
      for (final plate in plates.reversed) ...[
        Builder(
          builder: (_) {
            final f = (plate / heaviest).clamp(0.0, 1.0);
            return Container(
              width:
                  height *
                  (0.07 + 0.09 * f) *
                  (squeeze && plates.length > 4
                      ? (4 / plates.length).clamp(0.5, 1.0)
                      : 1.0),
              height: height * (0.45 + 0.55 * f),
              color: solid ?? settings.plateColor(plate),
            );
          },
        ),
        // A hair between plates, so two the same read as two.
        SizedBox(width: solid == null ? 1 : height * 0.03),
      ],
      // The bar on its way to the other end.
      Container(width: height * 0.3, height: steel, color: solid ?? t.barSteel),
    ];
    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: mirrored ? parts.reversed.toList() : parts,
      ),
    );
  }
}

/// The bar loaded for [weightLb] (stored pounds), small: inline wherever a
/// set's load is shown. Under the bar, a fixed barbell.
class PlateVisualization extends StatelessWidget {
  final double weightLb;

  const PlateVisualization({super.key, required this.weightLb});

  Color _plateColor(BuildContext context, double plate) =>
      context.read<SettingsProvider>().plateColor(plate);

  @override
  Widget build(BuildContext context) {
    // Rebuilds when the unit, the bar or the plate colours change.
    final SettingsProvider(weightUnit: unit, barWeight: bar) = context
        .watch<SettingsProvider>();
    final weight = displayWeightFromPounds(weightLb, unit);
    final plates = calcPlatesPerSide(weight, unit, bar: bar);
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: isFixedBar(weight, bar: bar)
          ? _buildFixedBar(context, fixedBarSize(weight, unit))
          : _buildBarbell(context, plates, unit),
    );
  }

  /// A fixed barbell: a solid end each side of the bar.
  Widget _buildFixedBar(BuildContext context, double size) {
    final t = context.tokens;
    final end = FixedBarEnd(size: size, height: 32);
    return SizedBox(
      height: 32,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          end,
          Container(width: 24, height: 4, color: t.barSteel),
          end,
        ],
      ),
    );
  }

  Widget _buildBarbell(
    BuildContext context,
    List<double> plates,
    WeightUnit unit,
  ) {
    final t = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Left side plates.
        ...plates.reversed.map((plate) {
          final width = inlinePlateWidth(plate, unit);
          final color = _plateColor(context, plate);
          return Padding(
            padding: const EdgeInsets.only(left: 1),
            child: Container(
              width: width,
              height: 32,
              decoration: BoxDecoration(color: color, borderRadius: t.brXs),
            ),
          );
        }),
        const SizedBox(width: 1),
        // Bar.
        Container(
          width: 24,
          height: 32,
          alignment: Alignment.center,
          child: Container(
            width: 24,
            height: 4,
            decoration: BoxDecoration(color: t.barSteel),
          ),
        ),
        const SizedBox(width: 1),
        // Right side plates.
        ...plates.map((plate) {
          final width = inlinePlateWidth(plate, unit);
          final color = _plateColor(context, plate);
          return Padding(
            padding: const EdgeInsets.only(right: 1),
            child: Container(
              width: width,
              height: 32,
              decoration: BoxDecoration(color: color, borderRadius: t.brXs),
            ),
          );
        }),
      ],
    );
  }
}

/// A small dumbbell: a plate each end of a short handle.
class DumbbellShape extends StatelessWidget {
  const DumbbellShape({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 22,
          decoration: BoxDecoration(
            color: t.dumbbellPlate,
            borderRadius: t.brSm,
          ),
        ),
        Container(
          width: 18,
          height: 4,
          decoration: BoxDecoration(
            color: t.dumbbellHandle,
            borderRadius: t.brSm,
          ),
        ),
        Container(
          width: 7,
          height: 22,
          decoration: BoxDecoration(
            color: t.dumbbellPlate,
            borderRadius: t.brSm,
          ),
        ),
      ],
    );
  }
}

/// How thick [plate] (in [unit]) is drawn in [PlateVisualization]: by its
/// place among the unit's plates, heaviest thickest, so a 20 kg plate is
/// drawn like a 35 lb one.
double inlinePlateWidth(double plate, WeightUnit unit) {
  const widths = <double>[10, 9, 8, 6, 4, 2];
  final rank = standardPlates(unit).indexOf(plate);
  if (rank < 0) return 3;
  return widths[min(rank, widths.length - 1)];
}
