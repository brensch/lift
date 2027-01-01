/// The figure's colours, out of the theme's.
library;

import 'dart:math' as math;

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

/// The muscles that can't be seen from any side, or only as a sliver, and the
/// ones over each. Measured in the lab, over the exercises that work each most.
const _over = {
  'transversus_abdominis': ['rectus_abdominis', 'external_oblique'],
  'internal_oblique': ['external_oblique'],
  'quadratus_lumborum': ['erector_spinae'],
  'deep_spinal_muscles': ['erector_spinae'],
  'serratus_posterior_inferior': ['latissimus_dorsi'],
  'rhomboids': ['trapezius_middle'],
  'semispinalis_capitis': ['trapezius_upper'],
  'suprahyoid_muscles': ['infrahyoid_muscles'],
  'pectoralis_minor': ['pectoralis_major_sternocostal'],
  'subscapularis': ['pectoralis_major_sternocostal', 'deltoid_anterior'],
  'supraspinatus': ['trapezius_upper'],
  'coracobrachialis': ['biceps_brachii_short'],
  'supinator': ['brachioradialis', 'extensor_digitorum'],
  'flexor_digitorum_profundus': ['flexor_digitorum_superficialis'],
  'piriformis': ['gluteus_maximus'],
  'deep_hip_rotators': ['gluteus_maximus'],
  'gluteus_minimus': ['gluteus_medius'],
  'adductor_brevis': ['adductor_longus', 'pectineus'],
  'tibialis_posterior': ['soleus', 'gastrocnemius_medial'],
  'iliacus': ['rectus_femoris', 'sartorius'],
  'psoas_major': ['rectus_femoris', 'sartorius'],
  'vastus_intermedius': ['rectus_femoris'],
  'biceps_femoris_short': ['biceps_femoris_long'],
  'flexor_pollicis_longus': ['flexor_digitorum_superficialis'],
};

/// How much is lit of what lies over a muscle that can't be seen.
const _faint = 0.25;

/// The muscles an exercise works most, if none of them can be seen: the figure
/// lights what lies over them, and the page has to say so. Else none.
List<String> figureHidden(Map<String, double> shares) {
  final most = shares.values.fold(0.0, math.max);
  if (most == 0) return const [];
  final main = [
    for (final MapEntry(:key, :value) in shares.entries)
      if (value >= math.min(most, 0.9)) key,
  ];
  return main.every(_over.containsKey) ? main : const [];
}

/// What the figure lights: [shares], or only the muscles in [focus], all the
/// way.
Map<String, double> figureShares(
  Map<String, double> shares,
  Set<String>? focus,
) {
  final lit = focus == null
      ? shares
      : {for (final muscle in focus) muscle: 1.0};
  final hidden = figureHidden(lit);
  if (hidden.isEmpty) return lit;
  return {
    ...lit,
    for (final muscle in hidden)
      for (final over in _over[muscle]!) over: math.max(lit[over] ?? 0, _faint),
  };
}

/// The muscles the figure stripes: [striped], and what lies over those that
/// can't be seen, where [figureShares] lights it in their place.
Set<String> figureStriped(Set<String> striped, Map<String, double> shares) => {
  ...striped,
  for (final muscle in figureHidden(shares))
    if (striped.contains(muscle)) ..._over[muscle]!,
};

/// How far it is across from stripe to stripe in a picture [high] high.
double figureStripe(double high) => 7.8 * (high / 390).clamp(0.55, 1);

/// How wide the lines are in a picture [high] high, and how far around they
/// are smoothed: a small one has no room for the same lines.
double figureLine(double high) => 0.9 * (high / 240).clamp(0.35, 1);
const figureSmooth = 1.7;
