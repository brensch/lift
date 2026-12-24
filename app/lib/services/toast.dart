import 'package:material_ui/material_ui.dart';

import '../theme/theme_spec.dart';

/// The app's messenger: the one place a short message is shown from, so it
/// can be said from a provider with no context of its own. The app's
/// `MaterialApp` is given this key.
final appMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// A short message over the app, drawn by the app itself in its own face
/// and colours (the theme's snack bar), over whatever page is on show. It
/// was the phone's own toast, which on Android is the system's grey pill
/// with the app's icon in it, whatever colours it is asked for.
///
/// It looks as every message does (the theme's snack bar); an outcome
/// that went well or badly can colour it with [backgroundColor] and
/// [textColor]. With no app on screen there is nowhere to show it and
/// nothing happens.
void showToast({
  required String msg,
  Color? backgroundColor,
  Color? textColor,
  Duration duration = const Duration(seconds: 3),
  String? action,
  VoidCallback? onAction,
}) {
  final messenger = appMessengerKey.currentState;
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: action == null
            ? Text(msg, style: TextStyle(color: textColor))
            : _WithButton(
                msg: msg,
                textColor: textColor,
                action: action,
                onAction: () {
                  messenger.hideCurrentSnackBar();
                  onAction?.call();
                },
              ),
        padding: action == null
            ? null
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        backgroundColor: backgroundColor,
        duration: duration,
        // With something to tap it stays until dismissed for someone using
        // a screen reader, who needs the time to reach it.
        persist:
            action != null &&
            MediaQuery.accessibleNavigationOf(messenger.context),
      ),
    );
}

/// A message and what can be done about it: a white button at its right.
class _WithButton extends StatelessWidget {
  final String msg;
  final Color? textColor;
  final String action;
  final VoidCallback onAction;

  const _WithButton({
    required this.msg,
    required this.textColor,
    required this.action,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(
      children: [
        Expanded(
          child: Text(msg, style: TextStyle(color: textColor)),
        ),
        const SizedBox(width: 10),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: t.onPrimary,
            foregroundColor: t.primary,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            textStyle: t.buttonFont.style(
              fontSize: t.size.body,
              fontWeight: t.weight.bold,
            ),
          ),
          onPressed: onAction,
          child: Text(action),
        ),
      ],
    );
  }
}
