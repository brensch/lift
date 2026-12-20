/// The M and F buttons: beside the body on its page, and in Settings.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../providers/settings_provider.dart';

/// Which body is drawn, M or F, kept with the account.
class BodyFigurePicker extends StatelessWidget {
  const BodyFigurePicker({super.key});

  @override
  Widget build(BuildContext context) {
    final c = copy.muscles;
    final settings = context.watch<SettingsProvider>();
    return SegmentedButton<String>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
        minimumSize: WidgetStatePropertyAll(Size(36, 36)),
      ),
      segments: [
        ButtonSegment(value: 'm', label: Text(c.figureM)),
        ButtonSegment(value: 'f', label: Text(c.figureF)),
      ],
      selected: {settings.bodyFigure},
      onSelectionChanged: (picked) => settings.chooseBodyFigure(picked.single),
    );
  }
}
