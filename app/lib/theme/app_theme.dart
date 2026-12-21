import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

import 'schlift_spec.dart';
import 'app_icons.dart';
import 'theme_spec.dart';

/// Builds Flutter themes from a [ThemeSpec]. The spec holds every value;
/// this file only maps tokens onto Material's components, and attaches the
/// spec as a theme extension so widgets can read it (`context.tokens`).
class AppTheme {
  AppTheme._();

  /// The app's theme, built from [schliftSpec].
  static final theme = build(schliftSpec);

  /// The top of every bottom sheet: a flat 36×4 grab bar, and under it a
  /// line across the sheet's full width. A sheet that pads its content in
  /// passes that padding as [inset], so the line still meets the edges.
  /// [gap] is the space under the line; a sheet whose content draws its
  /// own dividers from the top passes 0 so they meet the line.
  static Widget sheetHandle(
    BuildContext context, {
    double inset = 0,
    double gap = 12,
  }) => SizedBox(
    width: double.infinity,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 4,
          margin: const EdgeInsets.only(top: 8, bottom: 8),
          color: Theme.of(context).colorScheme.outlineVariant,
        ),
        SizedBox(
          height: 1,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -inset,
                right: -inset,
                top: 0,
                bottom: 0,
                child: ColoredBox(color: Theme.of(context).dividerColor),
              ),
            ],
          ),
        ),
        SizedBox(height: gap),
      ],
    ),
  );

  /// Canonical elevated surface for a bottom sheet / dialog body (panel).
  static Color sheetColor(BuildContext context) =>
      Theme.of(context).bottomSheetTheme.backgroundColor ??
      Theme.of(context).colorScheme.surface;

  static ThemeData build(ThemeSpec s) {
    final controlShape = RoundedRectangleBorder(borderRadius: s.brSm);
    final buttonShape = RoundedRectangleBorder(borderRadius: s.brMd);
    TextStyle buttonText(double size, FontWeight weight) => GoogleFonts.getFont(
      s.buttonFont,
      fontSize: size,
      fontWeight: weight,
      letterSpacing: 0,
    );
    final inputBorder = OutlineInputBorder(
      borderRadius: s.brSm,
      borderSide: BorderSide(color: s.outline),
    );
    // Surfaces that sit over the page are flat: no shadow, set apart by a
    // line rather than a lift. A sheet runs edge to edge and stays square; a
    // dialog or a menu is a box, with the corners every box has.
    final sheetShape = Border(top: BorderSide(color: s.outline));
    final flatPanel = RoundedRectangleBorder(
      side: BorderSide(color: s.outline),
      borderRadius: s.brLg,
    );
    final typography = s.brightness == Brightness.light
        ? Typography.material2021().black
        : Typography.material2021().white;

    return ThemeData(
      useMaterial3: true,
      brightness: s.brightness,
      extensions: [s],
      scaffoldBackgroundColor: s.background,
      textTheme: _textTheme(typography, s),
      colorScheme: ColorScheme(
        brightness: s.brightness,
        surface: s.background,
        onSurface: s.text,
        primary: s.primary,
        onPrimary: s.onPrimary,
        secondary: s.secondary,
        onSecondary: s.text,
        tertiary: s.muted,
        onTertiary: s.background,
        error: s.error,
        onError: s.onError,
        surfaceContainerHighest: s.surfaceHigh,
        outline: s.outline,
        outlineVariant: s.outline,
      ),
      dividerColor: s.hairline,
      dividerTheme: DividerThemeData(color: s.hairline, thickness: 1, space: 1),
      // Android without the predictive back pages (Flutter's default there),
      // and the same FadeForwards opening it falls back to otherwise. Pages
      // live on two navigators (the shell's, and the root's over it), and a
      // predictive back swipe pops the top page of each at once: Connect AI
      // over the Programme page went back to home. Without it, the swipe
      // goes the way the back button and the back arrow do, one page.
      // Each page moves as itself, not as a picture of it: the picture is
      // swapped for the page as it lands, a pixel off, and text jumps.
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          ...const PageTransitionsTheme().builders,
          TargetPlatform.android: const FadeForwardsPageTransitionsBuilder(
            allowSnapshotting: false,
          ),
        },
      ),
      // Every page's back arrow is the same one, drawn for it by its title
      // bar: no page builds its own.
      actionIconTheme: ActionIconThemeData(
        backButtonIconBuilder: (_) => const Icon(AppIcons.back),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: s.background,
        foregroundColor: s.text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        // Every page's title ends in a line: the top line of what is under
        // it.
        shape: Border(bottom: BorderSide(color: s.hairline)),
        // Page titles in the buttons' face, regular weight.
        titleTextStyle: GoogleFonts.getFont(
          s.buttonFont,
          fontSize: s.size.titleLg,
          fontWeight: s.weight.regular,
          color: s.text,
        ),
      ),
      cardTheme: CardThemeData(
        color: s.panel,
        elevation: 0,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: s.hairline),
          borderRadius: s.brLg,
        ),
        margin: EdgeInsets.zero,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: s.primary,
          foregroundColor: s.onPrimary,
          shape: buttonShape,
          textStyle: buttonText(s.size.subtitle, s.weight.bold),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: s.text,
          side: BorderSide(color: s.hairline),
          shape: buttonShape,
          textStyle: buttonText(s.size.subtitle, s.weight.bold),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: s.text,
          textStyle: buttonText(s.size.bodyLg, s.weight.bold),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.transparent,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: OutlineInputBorder(
          borderRadius: s.brSm,
          borderSide: BorderSide(color: s.primary, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        labelStyle: TextStyle(color: s.muted),
        hintStyle: TextStyle(color: s.hint),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: s.panel,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: flatPanel,
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: s.background,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(
            right: Radius.circular(s.drawerRadius),
          ),
        ),
        endShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(
            left: Radius.circular(s.drawerRadius),
          ),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: s.panel,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        shape: flatPanel,
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(borderRadius: s.brSm),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: s.primary, borderRadius: s.brSm),
        textStyle: TextStyle(color: s.onPrimary),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(shape: controlShape),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: s.panel,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        modalElevation: 0,
        shadowColor: Colors.transparent,
        shape: sheetShape,
        // Full width on any screen, not Material's 640 cap.
        constraints: const BoxConstraints(maxWidth: double.infinity),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? s.primary
              : s.switchThumbOff,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? s.primary.withValues(alpha: 0.5)
              : s.hairline,
        ),
      ),
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(horizontal: 16),
      ),
      // A message is a flat bar the width of the screen, in the app's own
      // face, lifted clear of the bottom edge (and of anything pinned
      // there); square, as the rows and tables are.
      snackBarTheme: SnackBarThemeData(
        backgroundColor: s.primary,
        contentTextStyle: GoogleFonts.getFont(
          s.bodyFont,
          fontSize: s.size.bodyLg,
          fontWeight: s.weight.bold,
          color: s.onPrimary,
        ),
        behavior: SnackBarBehavior.floating,
        insetPadding: const EdgeInsets.only(bottom: 32),
        shape: const RoundedRectangleBorder(),
        elevation: 0,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: s.primary),
    );
  }

  static TextTheme _textTheme(TextTheme base, ThemeSpec s) {
    final bodyText = GoogleFonts.getTextTheme(s.bodyFont, base);

    TextStyle? scaled(TextStyle? style) {
      if (style == null || style.fontSize == null) return style;
      return style.copyWith(fontSize: style.fontSize! * s.fontScale);
    }

    TextStyle? heading(
      TextStyle? style, {
      required FontWeight weight,
      double? letterSpacing,
    }) {
      if (style == null) return null;
      return GoogleFonts.getFont(
        s.headingFont,
        textStyle: style,
        fontWeight: weight,
        letterSpacing: letterSpacing ?? style.letterSpacing,
      );
    }

    return bodyText.copyWith(
      displayLarge: heading(
        scaled(bodyText.displayLarge),
        weight: FontWeight.w800,
        letterSpacing: -0.8,
      ),
      displayMedium: heading(
        scaled(bodyText.displayMedium),
        weight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
      displaySmall: heading(
        scaled(bodyText.displaySmall),
        weight: FontWeight.w800,
        letterSpacing: -0.4,
      ),
      headlineLarge: heading(
        scaled(bodyText.headlineLarge),
        weight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      headlineMedium: heading(
        scaled(bodyText.headlineMedium),
        weight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
      headlineSmall: heading(
        scaled(bodyText.headlineSmall),
        weight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleLarge: heading(
        scaled(bodyText.titleLarge),
        weight: FontWeight.w700,
        letterSpacing: -0.2,
      ),
      titleMedium: heading(
        scaled(bodyText.titleMedium),
        weight: FontWeight.w500,
        letterSpacing: -0.1,
      ),
      titleSmall: heading(
        scaled(bodyText.titleSmall),
        weight: FontWeight.w500,
        letterSpacing: -0.05,
      ),
      bodyLarge: scaled(bodyText.bodyLarge),
      bodyMedium: scaled(bodyText.bodyMedium),
      bodySmall: scaled(bodyText.bodySmall),
      labelLarge: scaled(
        bodyText.labelLarge,
      )?.copyWith(fontWeight: FontWeight.w600),
      labelMedium: scaled(
        bodyText.labelMedium,
      )?.copyWith(fontWeight: FontWeight.w600),
      labelSmall: scaled(bodyText.labelSmall),
    );
  }
}

/// [child] in the light look whatever the page is in: what is drawn on
/// [ThemeSpec.lightBackdrop], and what leaves the app (the stickers).
class InLight extends StatelessWidget {
  final Widget child;

  const InLight({super.key, required this.child});

  @override
  Widget build(BuildContext context) =>
      Theme(data: AppTheme.theme, child: child);
}

/// Every face the app draws in, read from the bundled files before the
/// first frame. A face google_fonts hasn't loaded yet is drawn in the
/// platform's for a frame or more, and anything measured meanwhile (a
/// column of figures sized to its widest) keeps the fallback's widths.
/// The wordmark's face alone: the launch curtain's only text.
Future<void> loadWordmarkFont([ThemeSpec s = schliftSpec]) =>
    GoogleFonts.pendingFonts([
      GoogleFonts.getFont(s.wordmarkFont, fontWeight: s.wordmarkWeight),
    ]);

Future<void> loadFonts([ThemeSpec s = schliftSpec]) {
  const sans = [
    FontWeight.w400,
    FontWeight.w500,
    FontWeight.w600,
    FontWeight.w700,
    FontWeight.w800,
  ];
  const mono = [FontWeight.w400, FontWeight.w500];
  return GoogleFonts.pendingFonts([
    for (final font in {s.bodyFont, s.headingFont, s.buttonFont})
      for (final w in sans) GoogleFonts.getFont(font, fontWeight: w),
    for (final w in mono) GoogleFonts.getFont(s.monoFont, fontWeight: w),
    GoogleFonts.getFont(s.wordmarkFont, fontWeight: s.wordmarkWeight),
  ]);
}
