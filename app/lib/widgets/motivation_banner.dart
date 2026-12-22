/// Words a gym bro sent while you train (MultiplayerService.Motivate): a
/// banner along the top of the app, over every page, with their emoji
/// dancing down the screen until you say thanks.
library;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../logic/user_profile.dart';
import '../providers/multiplayer_provider.dart';
import '../theme/theme_spec.dart';
import 'emoji_dance.dart';
import 'user_square.dart';

/// [child] (the whole app), with the motivation on show over it, if one
/// is: the banner slides down from the top, the pages moving down under it,
/// and once it lands their emoji bursts out of it and dances over all of
/// it. Thanked, it slides away again, and the next, if any, comes in.
class MotivationOverlay extends StatelessWidget {
  final Widget child;

  const MotivationOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context) => _Slide(
    motivation: context.select<MultiplayerProvider?, Motivation?>(
      (mp) => mp?.motivation,
    ),
    child: child,
  );
}

class _Slide extends StatefulWidget {
  final Motivation? motivation;
  final Widget child;

  const _Slide({required this.motivation, required this.child});

  @override
  State<_Slide> createState() => _SlideState();
}

class _SlideState extends State<_Slide> with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 450),
    reverseDuration: const Duration(milliseconds: 280),
  )..addStatusListener(_moved);
  late final Animation<double> _down = CurvedAnimation(
    parent: _slide,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  /// The one on screen: the last, while it slides away.
  Motivation? _shown;

  /// It has landed: the emoji are out.
  bool _landed = false;

  /// Asked for less motion: Android's setting, or iOS's, which is its own.
  bool get _still =>
      MediaQuery.disableAnimationsOf(context) ||
      MediaQuery.of(context).reduceMotion;

  /// The one on screen is the one to show.
  bool get _right => widget.motivation?.id == _shown?.id;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(_Slide old) {
    super.didUpdateWidget(old);
    _follow();
  }

  void _follow() {
    if (_right) return;
    if (_shown == null || _still) {
      _show();
    } else {
      _slide.reverse();
    }
  }

  void _show() {
    _shown = widget.motivation;
    _landed = false;
    if (_shown == null) {
      _slide.value = 0;
    } else if (_still) {
      _slide.value = 1;
    } else {
      _slide.forward(from: 0);
    }
  }

  void _moved(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && !_right) {
      setState(_show);
    } else if (status == AnimationStatus.completed && !_still) {
      HapticFeedback.heavyImpact();
      setState(() => _landed = true);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    final top = MediaQuery.paddingOf(context).top;
    // The same tree either way, so the app under it keeps its state.
    return Stack(
      // The app fills the screen, as it would without this over it.
      fit: StackFit.expand,
      children: [
        AnimatedBuilder(
          animation: _down,
          // Built once, however often it moves.
          child: widget.child,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (shown != null)
                  ClipRect(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      heightFactor: _down.value,
                      // Said by a screen reader as it comes.
                      child: Semantics(
                        container: true,
                        liveRegion: true,
                        child: MotivationBanner(
                          motivation: shown,
                          // Thanked once: not again on its way out.
                          onThanks: _right
                              ? this.context.read<MultiplayerProvider>().thank
                              : null,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  // The page's own room for the status bar goes as the
                  // banner takes its place.
                  child: MediaQuery(
                    data: media.copyWith(
                      padding: media.padding.copyWith(
                        top: top * (1 - _down.value),
                      ),
                      viewPadding: media.viewPadding.copyWith(
                        top: media.viewPadding.top * (1 - _down.value),
                      ),
                    ),
                    // Apart from the banner, or the page's route hides it
                    // from a screen reader.
                    child: Semantics(container: true, child: child!),
                  ),
                ),
              ],
            );
          },
        ),
        if (shown != null && _landed && !_still)
          Positioned.fill(
            child: DancingEmojis(
              key: ValueKey(shown.id),
              emoji: normalizedProfileEmoji(shown.from.profileEmoji),
              from: Offset(0, top) + MotivationBanner.emojiCentre,
              presence: _down,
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
  final VoidCallback? onThanks;

  /// The middle of their emoji, from under the status bar.
  static const emojiCentre = Offset(_side + _square / 2, _above + _square / 2);
  static const double _side = 16;
  static const double _above = 12;
  static const double _square = 40;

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
          padding: const EdgeInsets.fromLTRB(_side, _above, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  UserSquare(
                    user: from,
                    size: _square,
                    emojiSize: t.size.title,
                  ),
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
