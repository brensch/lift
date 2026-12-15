import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../services/push_service.dart';
import '../services/toast.dart';
import '../theme/theme_spec.dart';
import '../logic/clock.dart';

/// What the app does for a prompt's answers ([PushAction.doing]): the
/// verbs the server may use. A new notification built from these needs no
/// new app; a new verb does.
class PushActions {
  /// Answer a request to train together.
  final Future<void> Function(String requestId, bool accept) respondJoinRequest;

  /// Join someone by their invite token.
  final Future<void> Function(String token) joinInvite;

  /// Open a page of the app.
  final void Function(String path) open;

  /// Open a suggestion made to them, by its id.
  final Future<void> Function(String id) openSuggestion;

  /// Open Home and the changes waiting there, [id] among them.
  final Future<void> Function(String id) openChanges;

  const PushActions({
    required this.respondJoinRequest,
    required this.joinInvite,
    required this.open,
    required this.openSuggestion,
    required this.openChanges,
  });

  /// Whether [action] is one this app can do (with what it needs).
  bool knows(PushAction action) => switch (action.doing) {
    'respond_join_request' =>
      action.args['request_id'] is String && action.args['accept'] is bool,
    'join_invite' => action.args['token'] is String,
    'open' => action.args['path'] is String,
    'dismiss' => true,
    _ => false,
  };

  Future<void> run(PushAction action) async {
    final args = action.args;
    switch (action.doing) {
      case 'respond_join_request':
        await respondJoinRequest(
          args['request_id'] as String,
          args['accept'] as bool,
        );
      case 'join_invite':
        await joinInvite(args['token'] as String);
      case 'open':
        open(args['path'] as String);
    }
  }
}

/// A tapped notification, opened: over, it says so; with a prompt, it asks
/// it; with a page, it opens it. Its notification goes once it's answered.
Future<void> openPushPayload(
  BuildContext context,
  PushPayload payload,
  PushActions actions,
) async {
  if (payload.expiredAt(Clock.nowMs())) {
    unawaited(PushService.dismiss(payload.group));
    showToast(msg: copy.push.expired);
    return;
  }
  final prompt = payload.prompt;
  if (prompt != null) {
    final answers = prompt.actions.where(actions.knows).toList();
    final chosen = await showDialog<PushAction>(
      context: context,
      builder: (dialog) => _PushPromptDialog(prompt: prompt, answers: answers),
    );
    unawaited(PushService.dismiss(payload.group));
    if (chosen != null) await actions.run(chosen);
    return;
  }
  if (payload.suggestionId.isNotEmpty) {
    await actions.openSuggestion(payload.suggestionId);
    return;
  }
  if (payload.changesSent) {
    await actions.openChanges(payload.changeId);
    return;
  }
  final path = payload.open;
  if (path != null) actions.open(path);
}

class _PushPromptDialog extends StatelessWidget {
  final PushPrompt prompt;
  final List<PushAction> answers;

  const _PushPromptDialog({required this.prompt, required this.answers});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AlertDialog(
      title: Text(prompt.title, style: TextStyle(fontWeight: t.weight.heavy)),
      content: prompt.body.isEmpty ? null : Text(prompt.body),
      actions: [
        if (answers.isEmpty)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(copy.push.ok),
          ),
        for (final a in answers)
          a.primary
              ? FilledButton(
                  onPressed: () => Navigator.of(context).pop(a),
                  child: Text(a.label),
                )
              : TextButton(
                  onPressed: () => Navigator.of(context).pop(a),
                  child: Text(a.label, style: TextStyle(color: t.text)),
                ),
      ],
    );
  }
}
