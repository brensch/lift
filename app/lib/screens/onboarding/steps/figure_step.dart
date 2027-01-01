/// Setup: which body looks most like you, on a slider from F to M under it
/// (or, where only flat charts are drawn, one of the two side by side). It is
/// the body the figure has, and says where a lift never done starts (the
/// program's typical weight for that body). Words in app/copy.yaml.
library;

import 'package:material_ui/material_ui.dart';

import '../../../gen/copy.dart';
import '../../../logic/exercises.dart' show MuscleCatalog;
import '../../../theme/theme_spec.dart';
import '../../../widgets/body/body_figure.dart';
import '../../../widgets/body/body_figure_picker.dart';
import '../../../widgets/common/flat.dart';
import '../../../widgets/figure.dart';
import '../widgets/onboarding_page.dart';

class FigureStep extends StatelessWidget {
  /// From F (0) to M (1); null until one is picked.
  final double? mix;

  /// The emoji they picked a step before, on both bodies' faces.
  final String emoji;

  /// Where the slider is while it is held.
  final ValueChanged<double> onSlide;
  final ValueChanged<double> onPick;

  /// How big its butt is, -1 to 1.
  final double cake;
  final ValueChanged<double> onSlideCake;
  final ValueChanged<double> onPickCake;
  final VoidCallback onBack;
  final VoidCallback onNext;

  const FigureStep({
    super.key,
    required this.mix,
    required this.emoji,
    required this.onSlide,
    required this.onPick,
    required this.cake,
    required this.onSlideCake,
    required this.onPickCake,
    required this.onBack,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    final t = copy.onboarding.figure;
    return OnboardingPage(
      title: t.title,
      body: t.body,
      scroll: false,
      onBack: onBack,
      primary: OnboardingNext(
        label: copy.onboarding.next,
        onPressed: mix == null ? null : onNext,
      ),
      children: MuscleCatalog.small ? _slid() : [_two()],
    );
  }

  /// The figure takes what room the rest leaves, so that all of it is on
  /// any screen at once.
  List<Widget> _slid() {
    final mix = this.mix ?? 0.5;
    return [
      Expanded(
        child: FigureOr(
          figure: (failed) => LiveFigure(
            mix: mix,
            face: emoji,
            label: copy.onboarding.figure.title,
            onFailed: failed,
          ),
          instead: Padding(
            padding: const EdgeInsets.all(FlatSection.margin),
            child: _flat(mix > 0.5 ? 'm' : 'f', emoji),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: FlatSection.margin,
          vertical: 8,
        ),
        child: Column(
          children: [
            BodySlider(mix: mix, onSlide: onSlide, onDone: onPick),
            CakeSlider(cake: cake, onSlide: onSlideCake, onDone: onPickCake),
          ],
        ),
      ),
    ];
  }

  Widget _two() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Row(
      children: [
        for (final (at, key, label) in [
          (0.0, 'f', copy.muscles.figureF),
          (1.0, 'm', copy.muscles.figureM),
        ]) ...[
          if (key == 'm') const SizedBox(width: 12),
          Expanded(
            child: _Choice(
              figure: key,
              emoji: emoji,
              label: label,
              selected: mix != null && (mix! < 0.5) == (at < 0.5),
              onTap: () => onPick(at),
            ),
          ),
        ],
      ],
    ),
  );
}

/// The muscle chart of [figure], "m" or "f", from the front: any phone can
/// draw it.
Widget _flat(String figure, String emoji) => BodyFigure(
  volume: const [],
  recovery: const [],
  figure: figure,
  frontOnly: true,
  face: emoji,
);

/// How tall each body is drawn.
const double _figureHeight = 240;

/// One body to pick: its muscle chart from the front.
class _Choice extends StatelessWidget {
  final String figure;
  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _Choice({
    required this.figure,
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? t.primary.withValues(alpha: 0.08) : t.panel,
        shape: RoundedRectangleBorder(
          borderRadius: t.brLg,
          side: BorderSide(
            color: selected ? t.primary : t.hairline,
            width: selected ? 3 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            // Both bodies the same height, whatever their shape.
            child: SizedBox(
              height: _figureHeight,
              child: Center(child: _flat(figure, emoji)),
            ),
          ),
        ),
      ),
    );
  }
}
