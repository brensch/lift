/// Whose body the figure has: beside it on its page, and in Settings.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart' show MuscleCatalog;
import '../../providers/settings_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';

/// Which body is drawn, kept with the account: anywhere from M to F, or one
/// of the two where only flat charts are drawn.
class BodyFigurePicker extends StatelessWidget {
  const BodyFigurePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    if (!MuscleCatalog.small) return const _Letters();
    return SizedBox(
      width: _beside,
      child: BodySlider(
        mix: settings.bodyMixSlid,
        onSlide: settings.slideBody,
        onDone: settings.chooseBody,
      ),
    );
  }
}

/// How much of a backside the body has, kept with the account.
class CakePicker extends StatelessWidget {
  const CakePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return SizedBox(
      width: _beside,
      child: CakeSlider(
        cake: settings.cakeSlid,
        onSlide: settings.slideCake,
        onDone: settings.chooseCake,
      ),
    );
  }
}

/// How wide a slider is at the end of a row; elsewhere it is as wide as it can
/// be.
const double _beside = 176;

/// A slider from M to F.
class BodySlider extends StatelessWidget {
  final double mix;

  /// Where it is as it moves, and where it is let go.
  final ValueChanged<double> onSlide;
  final ValueChanged<double> onDone;

  const BodySlider({
    super.key,
    required this.mix,
    required this.onSlide,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) => _Slider(
    value: mix,
    least: 0,
    sign: const Icon(AppIcons.bothGenders),
    said: (v) => copy.muscles.bodyMix
        .replaceAll('{m}', '${100 - (v * 100).round()}')
        .replaceAll('{f}', '${(v * 100).round()}'),
    onSlide: onSlide,
    onDone: onDone,
  );
}

/// A slider from less of a backside to more.
class CakeSlider extends StatelessWidget {
  final double cake;
  final ValueChanged<double> onSlide;
  final ValueChanged<double> onDone;

  const CakeSlider({
    super.key,
    required this.cake,
    required this.onSlide,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) => _Slider(
    value: cake,
    least: -1,
    sign: Text(copy.muscles.cakeSign),
    said: (v) =>
        copy.muscles.cakeSaid.replaceAll('{n}', '${(50 + v * 50).round()}'),
    onSlide: onSlide,
    onDone: onDone,
  );
}

class _Slider extends StatelessWidget {
  final double value;
  final double least;

  /// What stands before it.
  final Widget sign;
  final String Function(double) said;
  final ValueChanged<double> onSlide;
  final ValueChanged<double> onDone;

  const _Slider({
    required this.value,
    required this.least,
    required this.sign,
    required this.said,
    required this.onSlide,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        ExcludeSemantics(
          // As wide whichever it is, so that one under another lines up.
          child: SizedBox(
            width: 1.5 * t.size.title,
            child: Center(
              child: IconTheme.merge(
                data: IconThemeData(size: 1.3 * t.size.title, color: t.text),
                child: DefaultTextStyle.merge(
                  style: TextStyle(fontSize: t.size.title),
                  child: sign,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: t.hairline,
              inactiveTrackColor: t.hairline,
              trackShape: const _EvenTrack(),
              thumbColor: t.primary,
              overlayColor: t.primary.withValues(alpha: 0.12),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 18),
            ),
            child: Slider(
              value: value,
              min: least,
              semanticFormatterCallback: said,
              onChanged: onSlide,
              onChangeEnd: onDone,
            ),
          ),
        ),
      ],
    );
  }
}

/// A line as thick before the thumb as after it: neither end is the nothing
/// that the other is more of.
class _EvenTrack extends RoundedRectSliderTrackShape {
  const _EvenTrack();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
    double additionalActiveTrackHeight = 0,
  }) => super.paint(
    context,
    offset,
    parentBox: parentBox,
    sliderTheme: sliderTheme,
    enableAnimation: enableAnimation,
    textDirection: textDirection,
    thumbCenter: thumbCenter,
    secondaryOffset: secondaryOffset,
    isDiscrete: isDiscrete,
    isEnabled: isEnabled,
    additionalActiveTrackHeight: additionalActiveTrackHeight,
  );
}

/// M and F, one of them on.
class _Letters extends StatelessWidget {
  const _Letters();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.muscles;
    final settings = context.watch<SettingsProvider>();
    // As the app's tabs: plain letters, a line under the chosen one.
    Widget letter(String figure, String label) {
      final on = settings.bodyFigure == figure;
      return Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? null : () => settings.chooseBody(figure == 'f' ? 1 : 0),
          child: SizedBox(
            width: 32,
            height: 44,
            child: Center(
              child: Container(
                width: 20,
                alignment: Alignment.center,
                height: 28,
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      width: 3,
                      color: on ? t.primary : Colors.transparent,
                    ),
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: t.size.body,
                    height: 1,
                    fontWeight: t.weight.bold,
                    color: on ? t.text : t.muted,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [letter('m', c.figureM), letter('f', c.figureF)],
    );
  }
}
