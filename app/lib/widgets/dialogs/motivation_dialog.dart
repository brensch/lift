/// The workout's motivational quote, in a pop-up: the quote and who it is
/// by, a way to suggest one, and a button to thank it and close it.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../logic/motivation.dart';
import '../../screens/quotes_screen.dart';
import '../../theme/theme_spec.dart';

Future<void> showMotivationDialog(BuildContext context, Motivation quote) =>
    showDialog<void>(
      context: context,
      builder: (dialog) => MotivationDialog(
        quote: quote,
        onSuggest: () {
          Navigator.pop(dialog);
          unawaited(openQuotes(context));
        },
      ),
    );

/// A quote, [size] big, over who it is by.
class QuoteWords extends StatelessWidget {
  final Motivation quote;
  final double size;

  const QuoteWords(this.quote, {super.key, required this.size});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          quote.text,
          style: TextStyle(
            fontSize: size,
            fontWeight: t.weight.bold,
            color: t.text,
            height: 1.25,
          ),
        ),
        if (quote.by.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            motivationBy(quote),
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ],
      ],
    );
  }
}

/// The pop-up itself: its title, [quote], and its buttons.
class MotivationDialog extends StatelessWidget {
  final Motivation quote;

  /// The button to suggest one; none without it.
  final VoidCallback? onSuggest;

  const MotivationDialog({super.key, required this.quote, this.onSuggest});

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
      content: SingleChildScrollView(
        child: QuoteWords(quote, size: t.size.titleLg),
      ),
      actions: [
        if (onSuggest != null)
          TextButton(
            onPressed: onSuggest,
            child: Text(
              copy.motivation.suggest,
              style: TextStyle(color: t.text),
            ),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: Text(copy.motivation.close),
        ),
      ],
    );
  }
}
