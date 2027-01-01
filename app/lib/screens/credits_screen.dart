/// Whose work the app is built on, as their licences ask it to be said.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.credits;
    final words = TextStyle(fontSize: t.size.body, height: 1.5, color: t.text);
    return FlatPage(
      title: c.title,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlatHeading(c.figure),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
            // A licence's address can be copied.
            child: SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  Text(c.figureBy, style: words),
                  Text(c.figureChanged, style: words.copyWith(color: t.muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
