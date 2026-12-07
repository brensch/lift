/// The workout's motivational quote, in a pop-up: the quote, and under it a
/// line saying it is this workout's.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../theme/theme_spec.dart';

Future<void> showMotivationDialog(BuildContext context, String quote) =>
    showDialog<void>(
      context: context,
      builder: (_) => MotivationDialog(quote: quote),
    );

/// The pop-up itself: [quote], the line under it, and the close button.
class MotivationDialog extends StatelessWidget {
  final String quote;

  const MotivationDialog({super.key, required this.quote});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AlertDialog(
      title: Text(
        copy.motivation.title,
        style: TextStyle(
          fontSize: t.size.headline,
          fontWeight: t.weight.regular,
        ),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            quote,
            style: TextStyle(
              fontSize: t.size.titleLg,
              fontWeight: t.weight.bold,
              color: t.text,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            copy.motivation.footer,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(copy.motivation.close),
        ),
      ],
    );
  }
}
