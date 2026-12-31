/// The figure's colours, out of the theme's.
library;

import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';
import 'figure_renderer.dart';

/// Which way the figure is seen from.
enum FigureSide { front, back }

FigureInk figureInk(BuildContext context) {
  final t = context.tokens;
  final dark = t.brightness == Brightness.dark;
  Color between(double share) => Color.lerp(t.background, t.text, share)!;
  return FigureInk(
    paper: Color.lerp(t.background, Colors.white, dark ? 0.9 : 0.65)!,
    most: t.primary,
    line: dark ? t.background : between(0.56),
    kit: [between(0.27), between(0.4), between(0.15), between(0.34)],
  );
}

/// [shares], or only the muscles in [focus], all the way.
Map<String, double> figureShares(
  Map<String, double> shares,
  Set<String>? focus,
) => focus == null ? shares : {for (final muscle in focus) muscle: 1};

/// How far between the two bodies [body] is.
double figureMix(String body) => body == 'f' ? 1 : 0;

/// How wide the lines are in a picture [high] high, and how far around they
/// are smoothed: a small one has no room for the same lines.
double figureLine(double high) => 0.9 * (high / 240).clamp(0.35, 1);
const figureSmooth = 1.7;
