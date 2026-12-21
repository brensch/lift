import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/theme_spec.dart';

/// Under the app while it opens: SCHLIFT on the app's ground, still, from
/// the first frame, as the phone's own launch screen has it, so the
/// hand-over can't be seen. Once the first page has its content
/// ([LaunchCurtain.ready]) it wipes in over the word, soft-edged, and the
/// word underneath never moves.
class LaunchCurtain extends StatefulWidget {
  final Widget child;

  const LaunchCurtain({super.key, required this.child});

  static final _ready = ValueNotifier(false);

  /// The page built now has its content: it can wipe in.
  static void ready() => _ready.value = true;

  @override
  State<LaunchCurtain> createState() => _LaunchCurtainState();
}

class _LaunchCurtainState extends State<LaunchCurtain>
    with SingleTickerProviderStateMixin {
  late final _wipe = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );

  /// The longest the picture waits: a slow start shows its page (and its
  /// spinner) rather than the picture.
  static const _longest = Duration(seconds: 2);
  Timer? _timeout;
  bool _done = false;

  /// The page keeps its state as the wrapping around it changes (hidden,
  /// wiping in, then nothing).
  final _page = GlobalKey();

  @override
  void initState() {
    super.initState();
    LaunchCurtain._ready.addListener(_reveal);
    _timeout = Timer(_longest, LaunchCurtain.ready);
  }

  void _reveal() {
    if (!LaunchCurtain._ready.value || _wipe.isAnimating || _done) return;
    // The page's own frame first: it wipes in drawn.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _wipe.forward().whenComplete(() {
        if (mounted) setState(() => _done = true);
      });
    });
  }

  @override
  void dispose() {
    _timeout?.cancel();
    LaunchCurtain._ready.removeListener(_reveal);
    _wipe.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final page = KeyedSubtree(key: _page, child: widget.child);
    if (_done) return page;
    if (MediaQuery.disableAnimationsOf(context) && _wipe.isAnimating) {
      _wipe.value = 1;
    }
    return Stack(
      children: [
        const Positioned.fill(child: ExcludeSemantics(child: _Mark())),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _wipe,
            builder: (context, page) {
              final t = Curves.easeInOutCubic.transform(_wipe.value);
              if (t == 0) {
                // Laid out and built, not yet shown or touched.
                return Offstage(child: page);
              }
              return IgnorePointer(
                ignoring: t < 1,
                child: ShaderMask(
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (rect) => LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    // A soft edge, a fifth of the screen deep, sweeping
                    // down from above the top to past the bottom.
                    stops: [t * 1.2 - 0.2, t * 1.2],
                    colors: const [Color(0xFFFFFFFF), Color(0x00FFFFFF)],
                  ).createShader(rect),
                  child: page,
                ),
              );
            },
            child: page,
          ),
        ),
      ],
    );
  }
}

/// The ground and SCHLIFT, still, where the phone's own launch screen has
/// it (scripts/launch_name.py draws that one): centred on the whole
/// screen, at the app bar's size.
class _Mark extends StatelessWidget {
  const _Mark();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return ColoredBox(
      color: t.background,
      child: Center(
        child: Text(
          copy.launch.name,
          textScaler: TextScaler.noScaling,
          // Over the app, not in a page: no Material gives it a style, so
          // it says every part of its own.
          style: t.wordmark(
            TextStyle(
              fontSize: t.size.titleLg,
              color: t.text,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      ),
    );
  }
}
