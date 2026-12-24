import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

import 'theme_spec.dart';

/// The app's look: warm grey hardware, signal orange, DM Sans and DM Mono
/// (the wordmark Space Mono), a little rounding on every box, sections square and edge to edge. Every
/// colour, font, size and radius the app draws with is here; change the look
/// by changing a value.
const _dmSans = Face(GoogleFonts.dmSans, GoogleFonts.dmSansTextTheme);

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
  menuScrim: Color(0x1F000000),
  menuShadow: Color(0x29000000),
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
  posters: Posters(
    orange: Color(0xFFFF4F00),
    paper: Color(0xFFDBDAD2),
    yellow: Color(0xFFFFC83D),
    sky: Color(0xFF9ED3F0),
    pink: Color(0xFFEE86B4),
    blue: Color(0xFF3C5FB0),
    green: Color(0xFF1E7A3C),
    violet: Color(0xFF5B2DB8),
    black: Color(0xFF111111),
  ),
  bodyFont: _dmSans,
  headingFont: _dmSans,
  buttonFont: _dmSans,
  monoFont: Face(GoogleFonts.dmMono, GoogleFonts.dmMonoTextTheme),
  monoHeaviest: FontWeight.w500,
  // Two faces. DM Sans for every word: text, headings, labels, buttons.
  // DM Mono for figures only (`ThemeSpec.mono`); it stops at medium, so a
  // figure asked for bolder is medium. The wordmark is Space Mono, the
  // logo's face, wobbling between its regular and its bold.
  wordmarkFont: Face(GoogleFonts.spaceMono, GoogleFonts.spaceMonoTextTheme),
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
    poster: 112,
  ),
  weight: FontWeights(
    regular: FontWeight.w400,
    medium: FontWeight.w500,
    bold: FontWeight.w700,
    // As heavy as words go: DM Sans's bold.
    heavy: FontWeight.w700,
  ),
);
