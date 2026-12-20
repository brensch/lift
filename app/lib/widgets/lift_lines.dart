/// A finished workout's lifts on its summary, a line each: the name at the
/// left, the sets as circles and the weight at the right, every row's
/// circles one size, shrunk to fit and wrapping only past their smallest.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../gen/workout/v1/settings.pb.dart';
import '../logic/weight_units.dart';
import '../share/share_workout.dart';
import '../theme/theme_spec.dart';

/// How the lines are drawn: on the page (ink, ruled between) or on a share
/// card (its own ink and shadows, no rules, no side margin).
class LiftLinesLook {
  /// The names, figures and circles; the page's text when null.
  final Color? ink;

  /// The reps on a filled circle; the page's background when null.
  final Color? onInk;

  /// The warmups' circles; the page's muted text when null.
  final Color? quiet;
  final List<Shadow>? shadows;

  /// A hairline under each lift.
  final bool ruled;

  /// The margin at each side, and above and below each lift.
  final double pad;
  final double vertical;

  /// The weight at the end of each line.
  final bool weights;

  /// The most the circles grow to fill a line with room to spare (a card
  /// fills its width; the page keeps them at their size).
  final double most;

  const LiftLinesLook({
    this.ink,
    this.onInk,
    this.quiet,
    this.shadows,
    this.ruled = true,
    this.pad = 16,
    this.vertical = 12,
    this.weights = true,
    this.most = 1,
  });
}

/// The lifts, a line each, their circles all one size: as big as fits the
/// lift that needs the most room beside its name and weight.
class LiftLines extends StatelessWidget {
  final List<ShareLift> lifts;
  final WeightUnit unit;
  final LiftLinesLook look;

  /// A lift tapped (its progress, on the summary); none on a card.
  final void Function(ShareLift lift)? onTap;

  const LiftLines({
    super.key,
    required this.lifts,
    required this.unit,
    this.look = const LiftLinesLook(),
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final base = DefaultTextStyle.of(context).style;
        final scale = LiftLine.scaleFor([
          for (final l in lifts)
            LiftLine.fit(l, unit, constraints.maxWidth, t, scaler, base, look),
        ], most: look.most);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final l in lifts)
              if (onTap case final tap?)
                InkWell(
                  onTap: () => tap(l),
                  child: LiftLine(
                    lift: l,
                    unit: unit,
                    scale: scale,
                    look: look,
                  ),
                )
              else
                LiftLine(lift: l, unit: unit, scale: scale, look: look),
          ],
        );
      },
    );
  }
}

/// One lift in a line: its name at the left; at the right its sets as
/// circles of reps (warmups smaller, first; a drop or mini-set tight to the
/// set it follows; filled when every rep was done) and the weight. A lift
/// in a superset or circuit is marked at its left edge.
class LiftLine extends StatelessWidget {
  final ShareLift lift;
  final WeightUnit unit;

  /// The circles' size, of their full size: less where they'd not fit.
  final double scale;
  final LiftLinesLook look;

  const LiftLine({
    super.key,
    required this.lift,
    required this.unit,
    this.scale = 1,
    this.look = const LiftLinesLook(),
  });

  static const _gap = 8.0;
  static const _weightGap = 10.0;

  /// How wide a superset's mark is.
  static const _mark = 3.0;

  /// The least the circles shrink to; past it they wrap.
  static const _least = 0.6;

  /// The name never takes more of the row than this; past it, it wraps.
  static const _nameShare = 0.45;

  static TextStyle _nameStyle(ThemeSpec t, LiftLinesLook look) => TextStyle(
    fontSize: t.size.bodyLg,
    fontWeight: t.weight.bold,
    color: look.ink ?? t.text,
    shadows: look.shadows,
  );

  static TextStyle _weightStyle(ThemeSpec t, LiftLinesLook look) => t.mono(
    TextStyle(
      fontSize: t.size.body,
      fontWeight: t.weight.bold,
      color: look.ink ?? t.text,
      shadows: look.shadows,
    ),
  );

  static double _width(String text, TextStyle style, TextScaler scaler) =>
      (TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout()).width;

  /// "185 lb"; "95–125 lb" where it changed; null for bodyweight.
  static String? _weightOf(
    ShareLift lift,
    WeightUnit unit,
    LiftLinesLook look,
  ) {
    if (!look.weights) return null;
    final weights = [for (final s in lift.done) s.weightLb];
    final lo = weights.reduce(math.min);
    final hi = weights.reduce(math.max);
    if (hi <= 0) return null;
    if (lo == hi) return formatWeight(hi, unit, includeUnit: true);
    return '${formatWeight(lo, unit)}–${formatWeight(hi, unit, includeUnit: true)}';
  }

  /// The margin at the left: a superset's mark keeps clear of the name even
  /// on a card, which has none.
  static double _leftPad(ShareLift lift, LiftLinesLook look) =>
      lift.group.isEmpty ? look.pad : math.max(look.pad, 10);

  /// The circles' width at full size, gaps and all.
  static double _circlesWidth(ShareLift lift) {
    var w = lift.warmups.length * (20.0 + 3);
    for (var k = 0; k < lift.done.length; k++) {
      final set = lift.done[k];
      w += set.follows ? 24 : 28;
      w += k > 0 && set.follows
          ? 0
          : (k == 0 && lift.warmups.isNotEmpty ? 8 : 4);
    }
    return w;
  }

  /// The scale [lift]'s circles need to sit on one line in [width] beside
  /// its name (at its own width, up to [_nameShare] of the row) and its
  /// weight: 1 or more when they fit as they are.
  static double fit(
    ShareLift lift,
    WeightUnit unit,
    double width,
    ThemeSpec t,
    TextScaler scaler,
    TextStyle base,
    LiftLinesLook look,
  ) {
    // Less the superset's mark, when it has one.
    final inner =
        width -
        look.pad -
        _leftPad(lift, look) -
        (lift.group.isEmpty ? 0 : _mark);
    final weight = _weightOf(lift, unit, look);
    final weightW = weight == null
        ? 0.0
        : _width(weight, base.merge(_weightStyle(t, look)), scaler) +
              _weightGap;
    final nameW = math.min(
      _width(lift.name, base.merge(_nameStyle(t, look)), scaler),
      inner * _nameShare,
    );
    final room = inner - weightW - nameW - _gap;
    // A hair under: rounding must not tip it onto a second line.
    return room / _circlesWidth(lift) * 0.99;
  }

  /// The circles' size for a page of lifts that need [fits] each: as big as
  /// every lift that can be on one line, shrunk no further than [_least],
  /// fits, and grown no further than [most]. A lift that can't even then wraps (or goes under its name) and
  /// doesn't shrink the rest.
  @visibleForTesting
  static double scaleFor(Iterable<double> fits, {double most = 1}) =>
      fits.where((f) => f >= _least).fold(most, math.min);

  /// Whether circles [need]ing this much width would take more than two
  /// lines of [room] beside the name: then they go under it instead.
  static bool stacks(double room, double need) => room * 2 < need;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final weight = _weightOf(lift, unit, look);
    final full = look.ink ?? t.text;
    Widget circle(ShareSet set, {required bool small}) {
      final size = (small ? 20.0 : (set.follows ? 24.0 : 28.0)) * scale;
      final filled = !small && set.hit;
      final ink = small ? (look.quiet ?? t.muted) : full;
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: filled ? full : null,
          border: Border.all(color: ink, width: small ? 1 : 1.5),
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Text(
              set.figure,
              style: t.mono(
                TextStyle(
                  // Grown circles, grown figures; shrunk ones scale down.
                  fontSize:
                      (small ? t.size.caption : t.size.small) *
                      math.max(1, scale),
                  fontWeight: t.weight.bold,
                  color: filled ? (look.onInk ?? t.background) : ink,
                ),
              ),
            ),
          ),
        ),
      );
    }

    final circles = <Widget>[
      for (final w in lift.warmups)
        Padding(
          padding: EdgeInsets.only(left: 3 * scale),
          child: circle(w, small: true),
        ),
      for (var k = 0; k < lift.done.length; k++)
        Padding(
          // A drop or mini-set sits against the set it follows.
          padding: EdgeInsets.only(
            left:
                (k > 0 && lift.done[k].follows
                    ? 0
                    : (k == 0 && lift.warmups.isNotEmpty ? 8 : 4)) *
                scale,
          ),
          child: circle(lift.done[k], small: false),
        ),
    ];
    return Container(
      padding: EdgeInsets.fromLTRB(
        _leftPad(lift, look),
        look.vertical,
        look.pad,
        look.vertical,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: look.ruled ? BorderSide(color: t.hairline) : BorderSide.none,
          left: lift.group.isEmpty
              ? BorderSide.none
              : BorderSide(color: t.primary, width: _mark),
        ),
      ),
      // The name takes what the sets and weight leave; they keep to the
      // right, wrapping only when even at their smallest they won't fit.
      child: LayoutBuilder(
        builder: (context, c) {
          final scaler = MediaQuery.textScalerOf(context);
          // Measured as drawn: in the page's own font.
          final base = DefaultTextStyle.of(context).style;
          final weightW = weight == null
              ? 0.0
              : _width(weight, base.merge(_weightStyle(t, look)), scaler) +
                    _weightGap;
          final nameW = math.min(
            _width(lift.name, base.merge(_nameStyle(t, look)), scaler),
            c.maxWidth * _nameShare,
          );
          final room = math.max(0.0, c.maxWidth - weightW - nameW - _gap);
          final name = Text(lift.name, style: _nameStyle(t, look));
          final weighs = weight == null
              ? null
              : Padding(
                  padding: const EdgeInsets.only(left: _weightGap),
                  child: Text(weight, style: _weightStyle(t, look)),
                );
          Widget sets(double width) => ConstrainedBox(
            constraints: BoxConstraints(maxWidth: width),
            child: Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: 4,
              children: circles,
            ),
          );
          // Too many sets for beside the name: the name and weight on a
          // line, the sets under them at the right.
          if (stacks(room, _circlesWidth(lift) * scale)) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  children: [
                    Expanded(child: name),
                    ?weighs,
                  ],
                ),
                const SizedBox(height: 8),
                sets(c.maxWidth),
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: name),
              const SizedBox(width: _gap),
              sets(room),
              ?weighs,
            ],
          );
        },
      ),
    );
  }
}
