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
      width: 176,
      child: BodySlider(
        mix: settings.bodyMixSlid,
        onSlide: settings.slideBody,
        onDone: settings.chooseBody,
      ),
    );
  }
}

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
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.muscles;
    Widget end(String label) => ExcludeSemantics(
      child: Text(
        label,
        style: TextStyle(
          fontSize: t.size.body,
          fontWeight: t.weight.bold,
          color: t.muted,
        ),
      ),
    );
    return Row(
      children: [
        end(c.figureM),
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
              value: mix,
              semanticFormatterCallback: (v) => c.bodyMix
                  .replaceAll('{m}', '${100 - (v * 100).round()}')
                  .replaceAll('{f}', '${(v * 100).round()}'),
              onChanged: onSlide,
              onChangeEnd: onDone,
            ),
          ),
        ),
        end(c.figureF),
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
