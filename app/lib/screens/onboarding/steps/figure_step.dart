/// Setup: which body looks most like you. The men's and women's muscle
/// charts from the front, side by side; the one picked is the body the
/// muscle charts draw, and says where a lift never done starts (the
/// program's typical weight for that body). Words in app/copy.yaml.
library;

import 'package:material_ui/material_ui.dart';

import '../../../gen/copy.dart';
import '../../../logic/exercises.dart' show MuscleCatalog;
import '../../../theme/theme_spec.dart';
import '../../../widgets/body/body_figure.dart';
import '../../../widgets/figure.dart';
import '../widgets/onboarding_page.dart';

class FigureStep extends StatelessWidget {
  /// "m" or "f"; null until one is picked.
  final String? figure;

  /// The emoji they picked a step before, on both bodies' faces.
  final String emoji;
  final ValueChanged<String> onPick;
  final VoidCallback onBack;
  final VoidCallback onNext;

  const FigureStep({
    super.key,
    required this.figure,
    required this.emoji,
    required this.onPick,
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
        onPressed: figure == null ? null : onNext,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Row(
            children: [
              for (final (key, label) in [
                ('m', copy.muscles.figureM),
                ('f', copy.muscles.figureF),
              ]) ...[
                if (key == 'f') const SizedBox(width: 12),
                Expanded(
                  child: _Choice(
                    figure: key,
                    emoji: emoji,
                    label: label,
                    selected: figure == key,
                    onTap: () => onPick(key),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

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
    // Drawn flat: any phone can.
    final flat = BodyFigure(
      volume: const [],
      recovery: const [],
      figure: figure,
      frontOnly: true,
      face: emoji,
    );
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
              child: Center(
                child: MuscleCatalog.small
                    ? FigureOr(
                        figure: (failed) => StillFigure(
                          body: figure,
                          face: emoji,
                          onFailed: failed,
                        ),
                        instead: flat,
                      )
                    : flat,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
