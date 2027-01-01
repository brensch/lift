/// The yes/no prompt the app asks before an action that can't be taken
/// back.
library;

import 'package:material_ui/material_ui.dart';
import '../../theme/theme_spec.dart';

/// Whether the person confirmed. Dismissing the dialog counts as no.
/// [destructive] draws the confirm button in the error colours; [gentle]
/// makes [cancel] the button that stands out.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  required String cancel,
  bool destructive = false,
  bool gentle = false,
}) async {
  final colorScheme = Theme.of(context).colorScheme;
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(
            title,
            style: TextStyle(fontWeight: context.tokens.weight.heavy),
          ),
          content: Text(body),
          actions: [
            if (gentle) ...[
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(confirm),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(cancel),
              ),
            ] else ...[
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: destructive
                    ? FilledButton.styleFrom(
                        backgroundColor: colorScheme.error,
                        foregroundColor: colorScheme.onError,
                      )
                    : null,
                child: Text(confirm),
              ),
            ],
          ],
        ),
      ) ??
      false;
}
