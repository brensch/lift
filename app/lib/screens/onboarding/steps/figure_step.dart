/// Setup: which body looks most like you, on a slider from F to M under it.
/// It is the body the figure has, and says where a lift never done starts (the
/// program's typical weight for that body). Words in app/copy.yaml.
library;

import 'package:material_ui/material_ui.dart';

import '../../../gen/copy.dart';
import '../../../widgets/body/body_figure_picker.dart';
import '../../../widgets/common/flat.dart';
import '../../../widgets/figure.dart';
import '../widgets/onboarding_page.dart';

class FigureStep extends StatelessWidget {
  /// From F (0) to M (1).
  final double mix;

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
      primary: OnboardingNext(label: copy.onboarding.next, onPressed: onNext),
      children: _slid(),
    );
  }

  /// The figure takes what room the rest leaves, so that all of it is on
  /// any screen at once.
  List<Widget> _slid() {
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
            child: Center(child: Text(copy.liftInfo.noPicture)),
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
}
