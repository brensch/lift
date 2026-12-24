import 'package:material_ui/material_ui.dart';

/// A Google Fonts face, as the app draws in it: a style in it, or a whole
/// text theme. Each is the face's own function (`GoogleFonts.dmSans`), not
/// its name looked up among every Google font: that lookup's table, compiled
/// in whole, was most of the app's Dart, and Dart reads it all as the app
/// starts.
class Face {
  final TextStyle Function({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
  })
  style;
  final TextTheme Function([TextTheme? textTheme]) textTheme;

  const Face(this.style, this.textTheme);
}

/// Every design token the app draws with: colours, type and shape.
///
/// The spec is the single source of truth for the look. [AppTheme.build]
/// turns it into a [ThemeData] (and attaches the spec itself as a theme
/// extension), so widgets read tokens from the theme with `context.tokens`.
/// The app's values are in schlift_spec.dart. Nothing else hard-codes a
/// colour, font, text size, weight or radius.
/// The text sizes the app uses. Widgets pick a step by name
/// (`context.tokens.size.body`), never a number.
@immutable
class TypeScale {
  const TypeScale({
    required this.caption,
    required this.small,
    required this.body,
    required this.bodyLg,
    required this.subtitle,
    required this.title,
    required this.titleLg,
    required this.headline,
    required this.headlineLg,
    required this.display,
    required this.displayLg,
    required this.giant,
    required this.poster,
  });

  /// Tags, axis labels, the smallest print.
  final double caption;

  /// Secondary labels and metadata.
  final double small;

  /// Running text.
  final double body;
  final double bodyLg;
  final double subtitle;

  /// Card titles, menu items.
  final double title;
  final double titleLg;

  /// Screen titles.
  final double headline;
  final double headlineLg;

  /// Big numbers: weights, timers, totals.
  final double display;
  final double displayLg;
  final double giant;

  /// The one number a whole page is about.
  final double poster;
}

/// The four weights the app uses, by role.
@immutable
class FontWeights {
  const FontWeights({
    required this.regular,
    required this.medium,
    required this.bold,
    required this.heavy,
  });

  final FontWeight regular;
  final FontWeight medium;
  final FontWeight bold;

  /// Emphasis: titles, numbers, buttons.
  final FontWeight heavy;
}

/// Flat colours a whole page is drawn on: black words on the pale ones and
/// the orange, white on the deep ones.
@immutable
class Posters {
  const Posters({
    required this.orange,
    required this.paper,
    required this.yellow,
    required this.sky,
    required this.pink,
    required this.blue,
    required this.green,
    required this.violet,
    required this.black,
  });

  final Color orange, paper, yellow, sky, pink;
  final Color blue, green, violet, black;

  bool deep(Color ground) =>
      ground == blue || ground == green || ground == violet || ground == black;
}

@immutable
class ThemeSpec extends ThemeExtension<ThemeSpec> {
  const ThemeSpec({
    required this.background,
    required this.panel,
    required this.surfaceHigh,
    required this.text,
    required this.muted,
    required this.primary,
    required this.onPrimary,
    required this.secondary,
    required this.hairline,
    required this.outline,
    required this.hint,
    required this.switchThumbOff,
    required this.error,
    required this.onError,
    required this.success,
    required this.ready,
    required this.overdue,
    required this.resting,
    required this.yapping,
    required this.lifting,
    required this.short,
    required this.heart,
    required this.heartZones,
    required this.lightBackdrop,
    required this.clearDark,
    required this.clearLight,
    required this.barSteel,
    required this.sleeveSteel,
    required this.collarSteel,
    required this.plateEdge,
    required this.dumbbellPlate,
    required this.dumbbellHandle,
    required this.scrim,
    required this.menuScrim,
    required this.menuShadow,
    required this.series,
    required this.pride,
    required this.posters,
    required this.bodyFont,
    required this.headingFont,
    required this.buttonFont,
    required this.monoFont,
    required this.wordmarkFont,
    required this.wordmarkWeight,
    required this.monoHeaviest,
    required this.wordmarkScale,
    required this.wordmarkWobble,
    required this.fontScale,
    required this.radiusXs,
    required this.radiusSm,
    required this.radiusMd,
    required this.radiusLg,
    required this.radiusXl,
    required this.size,
    required this.weight,
    required this.drawerRadius,
  });

  // ─── Neutrals ──────────────────────────────────────────────────────
  /// Page ground: scaffold, app bar, drawer.
  final Color background;

  /// Raised surfaces: cards, sheets, dialogs.
  final Color panel;

  /// Filled controls and wells on the ground (surfaceContainerHighest).
  final Color surfaceHigh;

  final Color text;

  /// Secondary text (the colour scheme's tertiary).
  final Color muted;

  /// Filled buttons, focus rings, switches, progress.
  final Color primary;
  final Color onPrimary;
  final Color secondary;

  /// Dividers, card borders, outlined-button borders.
  final Color hairline;

  /// Input borders and the scheme's outline.
  final Color outline;

  /// A text field's example words, before anything is typed: lighter than
  /// [muted], so they never read as typed.
  final Color hint;
  final Color switchThumbOff;
  final Color error;
  final Color onError;

  // ─── Status: one colour per meaning ────────────────────────────────
  final Color success;

  /// Ready / done-today green on the home screen.
  final Color ready;

  /// Overdue amber.
  final Color overdue;

  /// The live workout states: lifting (counting up from Start), resting
  /// (blue countdown) and yapping (pink count-up).
  final Color resting;
  final Color yapping;
  final Color lifting;

  /// A set done with fewer reps than planned (amber).
  final Color short;

  /// Heart-rate icons.
  final Color heart;

  /// The heart-rate zones, Z1 (recovery) to Z5 (max).
  final List<Color> heartZones;

  // ─── Hardware: the drawn bars and dumbbells ────────────────────────
  /// The light ground the drawn bars and plates (and the invite QR code)
  /// sit on, so plate colours read the same whatever the page colour.
  final Color lightBackdrop;

  /// The squares that show "nothing here" behind a see-through share card,
  /// dark as Strava's: a white sticker and an orange line read on them as
  /// on most photos.
  final Color clearDark;
  final Color clearLight;

  /// The bar between the plates in the inline drawing.
  final Color barSteel;

  /// The loading sleeves outside the plates.
  final Color sleeveSteel;

  /// The collars inside the plates.
  final Color collarSteel;

  /// The outline round each plate.
  final Color plateEdge;

  final Color dumbbellPlate;
  final Color dumbbellHandle;

  /// The shade over the screen around the tutorial's spotlight.
  final Color scrim;

  /// The light shade over the page while a choice's menu is open.
  final Color menuScrim;

  /// The soft shadow under a choice's menu.
  final Color menuShadow;

  // ─── Categorical ───────────────────────────────────────────────────
  /// Chart lines, one per exercise (cycled), first one for single charts.
  final List<Color> series;

  /// The rainbow flag's six stripes, top to bottom: blended down the Pride
  /// app icon's coloured plate.
  final List<Color> pride;

  /// The grounds of a year's pages (2026 Huged), each a whole screen.
  final Posters posters;

  // ─── Type (Google Fonts faces) ─────────────────────────────────────
  final Face bodyFont;
  final Face headingFont;
  final Face buttonFont;

  /// Timers and other numbers that must not jiggle as they count.
  final Face monoFont;

  /// The SCHLIFT wordmark.
  final Face wordmarkFont;
  final FontWeight wordmarkWeight;

  /// The heaviest weight the mono font has: a figure asked for heavier is
  /// drawn at this, never a bold the font hasn't got faked over it.
  final FontWeight monoHeaviest;

  /// Multiplies the size each screen draws the wordmark at.
  final double wordmarkScale;

  /// How far each wordmark letter drifts as it wobbles, in logical pixels.
  final double wordmarkWobble;

  /// Multiplies the Material text theme's sizes (the text Material
  /// widgets draw for themselves, not [size]).
  final double fontScale;

  /// Every text size widgets draw at.
  final TypeScale size;

  /// Every font weight widgets draw at.
  final FontWeights weight;

  // ─── Shape ─────────────────────────────────────────────────────────
  /// The smallest corners: tags, swatches, chart labels.
  final double radiusXs;

  /// Chips, inputs, segmented controls, small buttons.
  final double radiusSm;

  /// Cards, primary call-to-action panels and every Material button.
  final double radiusMd;

  /// Large cards and selection panels.
  final double radiusLg;

  /// The largest panels.
  final double radiusXl;

  /// The side menu's open edge. 0 for a hard edge.
  final double drawerRadius;

  // ─── Derived ───────────────────────────────────────────────────────
  BorderRadius get brXs => BorderRadius.circular(radiusXs);
  BorderRadius get brSm => BorderRadius.circular(radiusSm);
  BorderRadius get brMd => BorderRadius.circular(radiusMd);
  BorderRadius get brLg => BorderRadius.circular(radiusLg);
  BorderRadius get brXl => BorderRadius.circular(radiusXl);

  /// Whether the ground is light or dark, from its colour.
  Brightness get brightness => ThemeData.estimateBrightnessForColor(background);

  /// [primary] as text on the page: darker, so it reads at any size.
  Color get primaryText => Color.lerp(primary, text, 0.38)!;

  /// Text that reads on [fill]: white on a dark fill; on a light one, the
  /// darker of the page's ink and its ground.
  Color inkOn(Color fill) {
    if (ThemeData.estimateBrightnessForColor(fill) == Brightness.dark) {
      return Colors.white;
    }
    return brightness == Brightness.light ? text : background;
  }

  /// [base] in the wordmark's font, weight and size.
  TextStyle wordmark([TextStyle base = const TextStyle()]) =>
      wordmarkFont.style(
        textStyle: base.copyWith(
          fontSize: base.fontSize == null
              ? null
              : base.fontSize! * wordmarkScale,
        ),
        fontWeight: wordmarkWeight,
      );

  /// [base] in the mono font. For figures only: a weight, a count, a clock,
  /// a code. Words are always in the body font, whatever they label.
  TextStyle mono([TextStyle base = const TextStyle()]) {
    final weight = base.fontWeight;
    return monoFont.style(
      textStyle: weight != null && weight.value > monoHeaviest.value
          ? base.copyWith(fontWeight: monoHeaviest)
          : base,
    );
  }

  /// [text], a line of words with figures in it, as spans: each figure (a
  /// weight, reps, "3×5 @ 175 lb", a count, a time) in the mono font, the
  /// words in [base]. Draw it with `Text.rich`.
  TextSpan figuresIn(String text, [TextStyle base = const TextStyle()]) {
    final figure = mono(base);
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in _figure.allMatches(text)) {
      if (m.start > at) spans.add(TextSpan(text: text.substring(at, m.start)));
      spans.add(TextSpan(text: m.group(0), style: figure));
      at = m.end;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return TextSpan(style: base, children: spans);
  }

  // A figure: digits (with their commas, points and colons), its unit, and
  // more of them joined by × or @ ("3×5 @ 175 lb", "175 lb × 5", "14:05").
  static final _figure = RegExp(
    r'[~+−]?\d[\d.,:]*k?(?:\s?(?:lb|kg|h|m|s|min)\b)?'
    r'(?:\s?[×@]\s?\d[\d.,:]*k?(?:\s?(?:lb|kg)\b)?)*',
  );

  /// A section's heading or a figure's label: small, bold, quiet words.
  /// Every heading band, metric label and row label is this, so they match.
  TextStyle label({Color? color}) => TextStyle(
    fontSize: size.body,
    fontWeight: weight.bold,
    color: color ?? muted,
  );

  /// This look in other colours: the type, shape and sizes stay.
  @override
  ThemeSpec copyWith({
    Color? background,
    Color? panel,
    Color? surfaceHigh,
    Color? text,
    Color? muted,
    Color? primary,
    Color? onPrimary,
    Color? secondary,
    Color? hairline,
    Color? outline,
    Color? hint,
    Color? switchThumbOff,
    Color? error,
    Color? onError,
    Color? success,
    Color? ready,
    Color? overdue,
    Color? resting,
    Color? yapping,
    Color? lifting,
    Color? short,
    Color? heart,
    List<Color>? heartZones,
    Color? lightBackdrop,
    Color? clearDark,
    Color? clearLight,
    Color? barSteel,
    Color? sleeveSteel,
    Color? collarSteel,
    Color? plateEdge,
    Color? dumbbellPlate,
    Color? dumbbellHandle,
    Color? scrim,
    Color? menuScrim,
    Color? menuShadow,
    List<Color>? series,
    List<Color>? pride,
    Posters? posters,
  }) => ThemeSpec(
    background: background ?? this.background,
    panel: panel ?? this.panel,
    surfaceHigh: surfaceHigh ?? this.surfaceHigh,
    text: text ?? this.text,
    muted: muted ?? this.muted,
    primary: primary ?? this.primary,
    onPrimary: onPrimary ?? this.onPrimary,
    secondary: secondary ?? this.secondary,
    hairline: hairline ?? this.hairline,
    outline: outline ?? this.outline,
    hint: hint ?? this.hint,
    switchThumbOff: switchThumbOff ?? this.switchThumbOff,
    error: error ?? this.error,
    onError: onError ?? this.onError,
    success: success ?? this.success,
    ready: ready ?? this.ready,
    overdue: overdue ?? this.overdue,
    resting: resting ?? this.resting,
    yapping: yapping ?? this.yapping,
    lifting: lifting ?? this.lifting,
    short: short ?? this.short,
    heart: heart ?? this.heart,
    heartZones: heartZones ?? this.heartZones,
    lightBackdrop: lightBackdrop ?? this.lightBackdrop,
    clearDark: clearDark ?? this.clearDark,
    clearLight: clearLight ?? this.clearLight,
    barSteel: barSteel ?? this.barSteel,
    sleeveSteel: sleeveSteel ?? this.sleeveSteel,
    collarSteel: collarSteel ?? this.collarSteel,
    plateEdge: plateEdge ?? this.plateEdge,
    dumbbellPlate: dumbbellPlate ?? this.dumbbellPlate,
    dumbbellHandle: dumbbellHandle ?? this.dumbbellHandle,
    scrim: scrim ?? this.scrim,
    menuScrim: menuScrim ?? this.menuScrim,
    menuShadow: menuShadow ?? this.menuShadow,
    series: series ?? this.series,
    pride: pride ?? this.pride,
    posters: posters ?? this.posters,
    bodyFont: bodyFont,
    headingFont: headingFont,
    buttonFont: buttonFont,
    monoFont: monoFont,
    wordmarkFont: wordmarkFont,
    wordmarkWeight: wordmarkWeight,
    monoHeaviest: monoHeaviest,
    wordmarkScale: wordmarkScale,
    wordmarkWobble: wordmarkWobble,
    fontScale: fontScale,
    size: size,
    weight: weight,
    radiusXs: radiusXs,
    radiusSm: radiusSm,
    radiusMd: radiusMd,
    radiusLg: radiusLg,
    radiusXl: radiusXl,
    drawerRadius: drawerRadius,
  );

  @override
  ThemeSpec lerp(ThemeSpec? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

extension ThemeSpecContext on BuildContext {
  /// The active [ThemeSpec]: every colour, font and radius to draw with.
  ThemeSpec get tokens => Theme.of(this).extension<ThemeSpec>()!;
}

/// The lines of a row in a list: one under it, and one over it a pixel up,
/// where the row above draws its own. So a list's first row has its top
/// line whatever is above it (a page's title draws one too), and no two
/// lines that meet are doubled. Every full-width row and block uses this,
/// never a [Border] or Divider of its own; one with a line on one side only
/// turns off the [over] or the [under].
class RowLines extends Border {
  final Color color;
  final bool over;

  RowLines(this.color, {this.over = true, bool under = true})
    : super(bottom: under ? BorderSide(color: color) : BorderSide.none);

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is RowLines &&
      other.color == color &&
      other.over == over;

  @override
  int get hashCode => Object.hash(super.hashCode, color, over);

  @override
  void paint(
    Canvas canvas,
    Rect rect, {
    TextDirection? textDirection,
    BoxShape shape = BoxShape.rectangle,
    BorderRadius? borderRadius,
  }) {
    super.paint(
      canvas,
      rect,
      textDirection: textDirection,
      shape: shape,
      borderRadius: borderRadius,
    );
    if (!over) return;
    canvas.drawRect(
      Rect.fromLTWH(rect.left, rect.top - 1, rect.width, 1),
      Paint()..color = color,
    );
  }
}
