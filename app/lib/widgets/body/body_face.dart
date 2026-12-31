import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../theme/theme_spec.dart';

/// The face the body charts wear: the person's emoji, or none when they
/// turned it off.
String bodyFace(BuildContext context) {
  final shown = context.select<SettingsProvider?, bool>(
    (s) => s?.showFace ?? false,
  );
  final emoji = context.select<AuthProvider?, String>(
    (a) => a?.profileEmoji ?? '',
  );
  return shown ? emoji : '';
}

/// The person's emoji and a switch: whether the body charts wear it.
class BodyFaceToggle extends StatelessWidget {
  const BodyFaceToggle({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final settings = context.read<SettingsProvider>();
    final on = context.select<SettingsProvider, bool>((s) => s.showFace);
    final emoji = context.select<AuthProvider?, String>(
      (a) => a?.profileEmoji ?? '',
    );
    if (emoji.isEmpty) return const SizedBox.shrink();
    return Semantics(
      label: copy.muscles.showFace,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(emoji, style: TextStyle(fontSize: t.size.title)),
          Switch(value: on, onChanged: settings.setShowFace),
        ],
      ),
    );
  }
}
