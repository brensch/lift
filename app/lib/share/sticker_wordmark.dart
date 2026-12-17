/// The SCHLIFT on the cards, wobbling, and the sticker that is only it.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';
import '../widgets/wordmark.dart';
import 'sticker_ink.dart';

/// How the SCHLIFT on the cards wobbles: one still moment of the app's
/// wobble, drawn afresh each time the share screen opens
/// ([newShareWobble]), each card its own.
int _wobbleSeed = 0;

/// A new wobble for the wordmark on the cards: the share screen, opening.
void newShareWobble() => _wobbleSeed = math.Random().nextInt(1 << 31);

/// [card] tells the cards apart: each wobbles its own way.
Widget wobblyWordmark(TextStyle style, {required int card}) => StillWordmark(
  style: style,
  seed: _wobbleSeed + card * 7919,
  // Hardly apart or out of line, so they stay evenly spaced; a little
  // more tilted than the app's, jumbled.
  across: 0.2,
  up: 0.5,
  tilt: 1.6,
);

/// The wordmark sticker.
Widget wordmarkSticker(ThemeSpec t, InkColors i) => wobblyWordmark(
  t.wordmark(
    TextStyle(fontSize: t.size.titleLg, color: i.fg, shadows: i.shadows),
  ),
  card: 1,
);
