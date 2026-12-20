/// The M and F buttons: beside the body on its page, and in Settings.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../providers/settings_provider.dart';
import '../../theme/theme_spec.dart';

/// Which body is drawn, M or F, kept with the account.
class BodyFigurePicker extends StatelessWidget {
  const BodyFigurePicker({super.key});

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
          onTap: on ? null : () => settings.chooseBodyFigure(figure),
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
