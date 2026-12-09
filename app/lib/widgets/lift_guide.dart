/// A lift's guide: its rep drawn in a few frames (standing, on the way
/// down, the bottom, back up), looped with a short cross-fade so it reads
/// as the movement. Only lifts with frames have one ([hasLiftGuide]).
/// When the phone asks for less motion it holds still on its first frame.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// How a lift's guide plays. Either frames, `assets/guides/<key>/1.webp`
/// on, with how long each shows (ms) and how long one takes to fade into
/// the next (none for drawn-frame animation, which reads best as hard
/// cuts); or, with no holds, one animated `guide.webp` that keeps its own
/// timing and loops.
class _Guide {
  final List<int> holds;
  final int fadeMs;
  const _Guide(this.holds, {this.fadeMs = 0});
  const _Guide.animated() : holds = const [], fadeMs = 0;
}

/// The lifts with a guide, by key.
const _guides = {
  // Standing, on the way down, the bottom, back up: a beat at the top
  // and the bottom.
  'squat': _Guide([700, 320, 520, 320], fadeMs: 180),
  // Pulled to the belly and lowered.
  'barbell_row': _Guide.animated(),
  // Lowered to the chest and pressed back up.
  'bench_press': _Guide.animated(),
  // The bar at the shoulders, pressed up, held locked out, lowered.
  'overhead_press': _Guide([
    600, 110, 110, 110, 110, 260, 260, 110, 110, 110, 110, 110, //
  ]),
};

bool hasLiftGuide(String exercise) => _guides.containsKey(exercise);

String _frame(String exercise, int i) =>
    'assets/guides/$exercise/${i + 1}.webp';

class LiftGuide extends StatefulWidget {
  final String exercise;
  final double size;

  const LiftGuide({super.key, required this.exercise, this.size = 112});

  @override
  State<LiftGuide> createState() => _LiftGuideState();
}

class _LiftGuideState extends State<LiftGuide> {
  int _at = 0;
  Timer? _next;

  _Guide? get _guide => _guides[widget.exercise];
  int get _count => _guide?.holds.length ?? 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Every frame read before the first shows: no blank between them.
    for (var i = 0; i < _count; i++) {
      precacheImage(AssetImage(_frame(widget.exercise, i)), context);
    }
    _schedule();
  }

  bool get _still => MediaQuery.of(context).disableAnimations;

  void _schedule() {
    _next?.cancel();
    if (_count < 2 || _still) return;
    _next = Timer(Duration(milliseconds: _guide!.holds[_at]), () {
      if (!mounted) return;
      setState(() => _at = (_at + 1) % _count);
      _schedule();
    });
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final guide = _guide;
    if (guide == null) return const SizedBox.shrink();
    if (guide.holds.isEmpty) {
      // An animated image plays only while its ticker runs: held off,
      // it shows its first frame.
      return SizedBox.square(
        dimension: widget.size,
        child: TickerMode(
          enabled: !_still,
          child: Image.asset(
            'assets/guides/${widget.exercise}/guide.webp',
            fit: BoxFit.contain,
          ),
        ),
      );
    }
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedSwitcher(
        duration: Duration(milliseconds: _guide!.fadeMs),
        child: Image.asset(
          _frame(widget.exercise, _at),
          key: ValueKey(_at),
          fit: BoxFit.contain,
          gaplessPlayback: true,
        ),
      ),
    );
  }
}
