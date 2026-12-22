/// Words a gym bro sent while you train (MultiplayerService.Motivate): a
/// banner along the top of the app, over every page, with their emoji
/// raining down the screen until you say thanks.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../logic/user_profile.dart';
import '../providers/multiplayer_provider.dart';
import '../theme/theme_spec.dart';
import 'emoji_shower.dart';
import 'user_square.dart';

/// [child] (the whole app), with the motivation on show over it, if one
/// is: the banner above the pages, which start under it, and the rain over
/// all of it.
class MotivationOverlay extends StatelessWidget {
  final Widget child;

  const MotivationOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final motivation = context.select<MultiplayerProvider?, Motivation?>(
      (mp) => mp?.motivation,
    );
    // The same tree either way, so the app under it keeps its state.
    return Stack(
      // The app fills the screen, as it would without this over it.
      fit: StackFit.expand,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (motivation != null)
              MotivationBanner(
                motivation: motivation,
                onThanks: context.read<MultiplayerProvider>().thank,
              ),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: motivation != null,
                child: child,
              ),
            ),
          ],
        ),
        if (motivation != null)
          Positioned.fill(
            child: EmojiRain(
              key: ValueKey(motivation.id),
              emoji: normalizedProfileEmoji(motivation.from.profileEmoji),
            ),
          ),
      ],
    );
  }
}

/// The sender's emoji on their colour, who it's from, their words as they
/// wrote them, and the way to say thanks.
class MotivationBanner extends StatelessWidget {
  final Motivation motivation;
  final VoidCallback onThanks;

  const MotivationBanner({
    super.key,
    required this.motivation,
    required this.onThanks,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final from = motivation.from;
    // Like the join-request banner: a panel with a rule under it.
    return Material(
      color: t.panel,
      shape: Border(bottom: BorderSide(color: t.primary, width: 2)),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UserSquare(user: from, size: 40, emojiSize: t.size.title),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          copy.motivate.from.replaceAll('{name}', from.name),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.muted,
                            fontWeight: t.weight.bold,
                            fontSize: t.size.small,
                          ),
                        ),
                        const SizedBox(height: 2),
                        // Another person's words: shown as plain text.
                        Text(
                          motivation.text,
                          // The way to say thanks stays on screen, whatever
                          // the text size.
                          maxLines: 5,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.text,
                            fontWeight: t.weight.bold,
                            fontSize: t.size.bodyLg,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: onThanks,
                  child: Text(copy.motivate.thanks),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
