/// A few words for a gym bro who is training: typed here and sent. Sent,
/// it closes and says so; refused, it says why and stays, with the words kept.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/group.pbenum.dart' show AppMoment;
import '../../providers/multiplayer_provider.dart';
import '../../services/achievements_won.dart';
import '../../services/toast.dart';
import '../../theme/theme_spec.dart';

/// The most a motivation says (the server's MOTIVATION_MOST_CHARS).
const motivationMostChars = 140;

/// Ask for words for [userId], and send them; too soon after the last, say
/// so instead.
Future<void> showMotivateDialog(BuildContext context, String userId) async {
  if (!context.read<MultiplayerProvider>().canMotivate(userId)) {
    showToast(msg: copy.errors.motivatedRecently);
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (_) => MotivateDialog(userId: userId),
  );
}

class MotivateDialog extends StatefulWidget {
  final String userId;

  const MotivateDialog({super.key, required this.userId});

  @override
  State<MotivateDialog> createState() => _MotivateDialogState();
}

class _MotivateDialogState extends State<MotivateDialog> {
  final _text = TextEditingController();
  bool _sending = false;

  /// The example in the empty box: the next every few seconds.
  int _hint = 0;
  late final Timer _hints;

  @override
  void initState() {
    super.initState();
    _hints = Timer.periodic(
      const Duration(seconds: 3),
      (_) => setState(() => _hint = (_hint + 1) % copy.motivate.hints.length),
    );
  }

  @override
  void dispose() {
    _hints.cancel();
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    final won = context.read<AchievementsWon?>();
    final error = await context.read<MultiplayerProvider>().motivate(
      widget.userId,
      _text.text,
    );
    if (error == null) won?.did(AppMoment.APP_MOMENT_SENT_MOTIVATION);
    if (!mounted) return;
    if (error == null) {
      Navigator.pop(context);
      showToast(msg: copy.motivate.sent);
      return;
    }
    setState(() => _sending = false);
    showToast(msg: error);
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.motivate;
    return AlertDialog(
      // With big text and the keyboard up there isn't room for it all.
      scrollable: true,
      title: Text(
        c.title,
        style: TextStyle(fontWeight: context.tokens.weight.heavy),
      ),
      content: TextField(
        controller: _text,
        autofocus: true,
        maxLength: motivationMostChars,
        // Room for the longest example, so the box keeps its size.
        minLines: 5,
        maxLines: 5,
        textCapitalization: TextCapitalization.sentences,
        decoration: InputDecoration(hintText: c.hints[_hint], hintMaxLines: 5),
        onChanged: (_) => setState(() {}),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(c.cancel),
        ),
        FilledButton(
          onPressed: _sending || _text.text.trim().isEmpty ? null : _send,
          child: Text(c.send),
        ),
      ],
    );
  }
}
