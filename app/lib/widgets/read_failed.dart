import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';

/// What a page couldn't fetch, said in [message], with a way to try
/// again.
class ReadFailed extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const ReadFailed({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: t.muted, fontSize: t.size.body),
            ),
          ),
          TextButton(onPressed: onRetry, child: Text(copy.startup.retry)),
        ],
      ),
    );
  }
}
