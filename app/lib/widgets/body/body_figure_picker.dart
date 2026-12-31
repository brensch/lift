/// Whose body the figure has: beside it on its page, and in Settings.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/exercises.dart' show MuscleCatalog;
import '../../providers/settings_provider.dart';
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
    from: copy.muscles.figureM,
    to: copy.muscles.figureF,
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
    from: copy.muscles.cakeLeast,
    to: copy.muscles.cakeMost,
    said: (v) =>
        copy.muscles.cakeSaid.replaceAll('{n}', '${(50 + v * 50).round()}'),
    onSlide: onSlide,
    onDone: onDone,
  );
}

class _Slider extends StatelessWidget {
  final double value;
  final double least;
  final String from;
  final String to;
  final String Function(double) said;
  final ValueChanged<double> onSlide;
  final ValueChanged<double> onDone;

  const _Slider({
    required this.value,
    required this.least,
    required this.from,
    required this.to,
    required this.said,
    required this.onSlide,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Wide enough for the longest, so that one under another lines up.
    Widget end(String label, {bool last = false}) => ExcludeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 42),
        child: Text(
          label,
          textAlign: last ? TextAlign.end : TextAlign.start,
          style: TextStyle(
            fontSize: t.size.body,
            fontWeight: t.weight.bold,
            color: t.muted,
          ),
        ),
      ),
    );
    return Row(
      children: [
        end(from),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: t.hairline,
              inactiveTrackColor: t.hairline,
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
        end(to, last: true),
      ],
    );
  }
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
