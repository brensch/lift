import 'package:material_ui/material_ui.dart';

import 'theme_spec.dart';

/// The app's look: warm grey hardware, signal orange, DM Sans and DM Mono
/// (the wordmark Space Mono), a little rounding on every box, sections square and edge to edge. Every
/// colour, font, size and radius the app draws with is here; change the look
/// by changing a value.
const schliftSpec = ThemeSpec(
  background: Color(0xFFDBDAD2),
  panel: Color(0xFFEDECE5),
  surfaceHigh: Color(0xFFCAC9C0),
  text: Color(0xFF111111),
  muted: Color(0xFF4A4A44),
  primary: Color(0xFFFF4F00),
  onPrimary: Colors.white,
  secondary: Color(0xFFCAC9C0),
  hairline: Color(0xFFB7B6AC),
  outline: Color(0xFF74746E),
  hint: Color(0xFFA09F96),
  switchThumbOff: Color(0xFFADACA2),
  error: Color(0xFFE0301E),
  onError: Colors.white,
  // State colours keep their hues but sit with the warm grey: less neon,
  // a touch deeper.
  // Ready: the rack is yours and nothing is started. The signal orange:
  // start the set.
  ready: Color(0xFFFF4F00),
  success: Color(0xFF3D8B4A),
  short: Color(0xFFD99A00),
  overdue: Color(0xFFA85F00),
  resting: Color(0xFF3C5FB0),
  // Lifting: a set has been started. Green: under way.
  lifting: Color(0xFF3D8B4A),
  // Yapping: rest has run out and the next set isn't started. Pink.
  yapping: Color(0xFFD94F8C),
  heart: Color(0xFFE11D48),
  heartZones: [
    Color(0xFF22C55E), // Z1: green
    Color(0xFFEAB308), // Z2: yellow
    Color(0xFFF59E0B), // Z3: amber
    Color(0xFFEF4444), // Z4: red
    Color(0xFFB91C1C), // Z5: deep red
  ],
  lightBackdrop: Colors.white,
  clearDark: Color(0xFF373737),
  clearLight: Color(0xFF525252),
  barSteel: Color(0xFFBDBDBD),
  sleeveSteel: Color(0xFF9E9E9E),
  collarSteel: Color(0xFF616161),
  plateEdge: Color(0x59000000),
  dumbbellPlate: Color(0xFF6B7280),
  dumbbellHandle: Color(0xFF111827),
  scrim: Color(0x8C000000),
  // Chart lines: deep, saturated, each distinct on the warm grey.
  series: [
    Color(0xFF1F4FD1), // blue
    Color(0xFFD03A00), // burnt orange
    Color(0xFF1E7A3C), // green
    Color(0xFFC2185B), // magenta
    Color(0xFF5B2DB8), // violet
    Color(0xFF00796B), // teal
    Color(0xFF8D5A00), // ochre
  ],
  // The rainbow flag, as it is flown.
  pride: [
    Color(0xFFE40303), // red
    Color(0xFFFF8C00), // orange
    Color(0xFFFFED00), // yellow
    Color(0xFF008026), // green
    Color(0xFF004DFF), // blue
    Color(0xFF750787), // violet
  ],
  bodyFont: 'DM Sans',
  headingFont: 'DM Sans',
  buttonFont: 'DM Sans',
  monoFont: 'DM Mono',
  monoHeaviest: FontWeight.w500,
  // Two faces. DM Sans for every word: text, headings, labels, buttons.
  // DM Mono for figures only (`ThemeSpec.mono`); it stops at medium, so a
  // figure asked for bolder is medium. The wordmark is Space Mono, the
  // logo's face, wobbling between its regular and its bold.
  wordmarkFont: 'Space Mono',
  wordmarkWeight: FontWeight.w400,
  wordmarkScale: 1.5,
  wordmarkWobble: 1.6,
  fontScale: 1.06,
  radiusXs: 4,
  radiusSm: 7,
  radiusMd: 9,
  radiusLg: 12,
  radiusXl: 14,
  drawerRadius: 0,
  // The small end runs large: nothing in the app is drawn under 12pt.
  size: TypeScale(
    caption: 12,
    small: 14,
    body: 16,
    bodyLg: 17,
    subtitle: 19,
    title: 21,
    titleLg: 25,
    headline: 28,
    headlineLg: 32,
    display: 40,
    displayLg: 48,
    giant: 64,
  ),
  weight: FontWeights(
    regular: FontWeight.w400,
    medium: FontWeight.w500,
    bold: FontWeight.w700,
    // As heavy as words go: DM Sans's bold.
    heavy: FontWeight.w700,
  ),
);

/// The same look at night: the warm grey turned down to charcoal. Only
/// colours differ; what isn't named here (the orange, the flag, the share
/// card's checks) is the light look's.
final schliftDarkSpec = schliftSpec.copyWith(
  background: const Color(0xFF1C1B18),
  panel: const Color(0xFF282722),
  surfaceHigh: const Color(0xFF383730),
  secondary: const Color(0xFF383730),
  text: const Color(0xFFEDECE5),
  muted: const Color(0xFFB3B2A8),
  hairline: const Color(0xFF3F3E37),
  outline: const Color(0xFF85847B),
  hint: const Color(0xFF76756C),
  switchThumbOff: const Color(0xFF85847B),
  // Lighter than by day, to stand off the charcoal as far.
  error: const Color(0xFFFF6250),
  onError: const Color(0xFF1C1B18),
  success: const Color(0xFF5FB96E),
  lifting: const Color(0xFF5FB96E),
  short: const Color(0xFFF0B83A),
  overdue: const Color(0xFFE39A3B),
  resting: const Color(0xFF7E9DEB),
  yapping: const Color(0xFFF07DB0),
  heart: const Color(0xFFFF5A7A),
  // Still light: the plates are read against it. White would glare.
  lightBackdrop: const Color(0xFFEDECE5),
  dumbbellHandle: const Color(0xFF9CA3AF),
  series: const [
    Color(0xFF7C9CFF), // blue
    Color(0xFFFF8A4C), // orange
    Color(0xFF5FC97A), // green
    Color(0xFFFF7FB2), // pink
    Color(0xFFB196FF), // violet
    Color(0xFF45C7B8), // teal
    Color(0xFFDDB04A), // ochre
  ],
);
