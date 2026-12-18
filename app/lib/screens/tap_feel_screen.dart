/// Settings → Tap feel: every haptic the phone has, as the sound page has
/// its sounds. A tap plays one and picks it.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/tap_felt.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';

/// Read what the phone has, then open.
Future<void> openTapFeel(BuildContext context) async {
  final feels = await TapFeel.available();
  if (!context.mounted) return;
  await Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => TapFeelScreen(feels: feels)));
}

class TapFeelScreen extends StatelessWidget {
  /// The phone's feels, as [TapFeel.available] said.
  final List<String> feels;

  const TapFeelScreen({super.key, required this.feels});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final names = {for (final f in copy.tapFeels) f.id: f.name};
    // None first; a feel copy has no name for yet goes by its id.
    final all = [TapFeel.none, ...feels];
    return Scaffold(
      appBar: AppBar(title: PageTitle(copy.settings.tapFeel)),
      body: ValueListenableBuilder<String>(
        valueListenable: TapFeel.chosen,
        builder: (context, chosen, _) => ListView.separated(
          itemCount: all.length,
          separatorBuilder: (_, __) =>
              Divider(height: 1, color: colorScheme.outline),
          itemBuilder: (context, i) {
            final feel = all[i];
            final picked = feel == chosen;
            return ListTile(
              leading: Icon(
                picked ? AppIcons.checkCircle : AppIcons.circle,
                color: picked ? colorScheme.primary : colorScheme.tertiary,
              ),
              title: Text(
                names[feel] ?? feel,
                style: TextStyle(
                  fontWeight: picked
                      ? context.tokens.weight.bold
                      : context.tokens.weight.regular,
                ),
              ),
              onTap: () {
                TapFeel.choose(feel);
                TapFeel.play(feel);
              },
            );
          },
        ),
      ),
    );
  }
}
