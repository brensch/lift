import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../providers/multiplayer_provider.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'user_square.dart';

/// A prompt shown at the top of the app when a training partner asks to train
/// together. The recipient approves or declines; approving pairs them into a
/// session. Sits above the page content so it can't be missed.
class JoinRequestBanner extends StatelessWidget {
  final JoinRequest request;

  const JoinRequestBanner({super.key, required this.request});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final name = request.fromUser.name.isNotEmpty
        ? request.fromUser.name
        : copy.joinRequest.someone;
    final mp = context.read<MultiplayerProvider>();

    // Orange up behind the status bar, whose icons are light on it.
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: t.primary,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Row(
              children: [
                UserSquare(
                  user: request.fromUser,
                  size: 40,
                  emojiSize: t.size.title,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    copy.joinRequest.wants.replaceAll('{name}', name),
                    style: TextStyle(
                      color: t.onPrimary,
                      fontWeight: t.weight.bold,
                      fontSize: t.size.body,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: copy.joinRequest.decline,
                  color: t.onPrimary,
                  icon: const Icon(AppIcons.close),
                  onPressed: () =>
                      mp.respondToJoinRequest(request.requestId, false),
                ),
                const SizedBox(width: 4),
                IconButton.filled(
                  tooltip: copy.joinRequest.accept,
                  style: IconButton.styleFrom(
                    backgroundColor: t.onPrimary,
                    foregroundColor: t.primary,
                  ),
                  icon: const Icon(AppIcons.check),
                  onPressed: () =>
                      mp.respondToJoinRequest(request.requestId, true),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
