/// An achievement as a bumper plate, in rubber of its picture's own colour:
/// the picture on the front, whose it is on the back, and a hole through it
/// for the bar. It turns slowly until a finger takes hold of it.
///
/// Its shape, light and shadows are `shaders/plate.frag`.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../logic/less_motion.dart';
import '../../services/app_logger.dart';
import '../../theme/theme_spec.dart';
import 'achievement_pictures.dart';
import 'drawing.dart';
import 'plate.dart';

/// How it turns by itself, in radians a second: once round in ten seconds.
const _idle = 2 * math.pi / 10;

/// How far it leans back to when let go, and how far it can be tipped.
const _lean = -0.14;
const _mostLean = 1.35;

/// The fastest a throw spins it, in radians a second.
const _fastest = 25.0;

/// Its radius, of its width.
const _radius = 0.47;

/// How many pixels across what is on its faces is drawn, on a page of its
/// own.
const _detail = 1200;

const _white = Color(0xFFF4F5F6);
const _black = Color(0xFF16181B);

/// A plate ready to draw: what is on its faces as pixels, and the shader
/// that turns it. Read before its page opens, so the page has it from its
/// first frame.
class LoadedPlate {
  final String achievement;
  final Color rubber;

  /// The letters on it: white, or black on rubber too pale for white.
  final Color ink;
  final ui.FragmentShader _shader;
  final List<ui.Image> _faces;
  bool _gone = false;

  /// How far round it is, and how far it is tipped: (0, 0) faces us.
  final turned = ValueNotifier<Offset>(Offset.zero);

  LoadedPlate._(
    this.achievement,
    this.rubber,
    this.ink,
    this._shader,
    this._faces,
  );

  /// [achievement]'s plate with [name], whose it is, on the back; null if
  /// this phone can't draw it, and its flat picture has to do. Its faces are
  /// drawn [detail] pixels across: fewer for a small one among several.
  static Future<LoadedPlate?> load(
    BuildContext context,
    String achievement, {
    required String name,
    int detail = _detail,
  }) async {
    final t = context.tokens;
    // The theme's own: over a page's Scaffold there is no text style.
    final words = Theme.of(
      context,
    ).textTheme.bodyMedium!.copyWith(fontWeight: t.weight.heavy, height: 1);
    final picture = achievementPictures[achievement];
    final rubber = picture == null ? _black : Drawing.ground(picture);
    final ink = rubber.computeLuminance() > 0.5 ? _black : _white;
    final front = AchievementPlate.painterOf(
      t,
      achievement,
      earned: true,
      printed: true,
    );
    _LettersPainter letters(Color color) =>
        _LettersPainter(name, words.copyWith(color: color));
    try {
      final (program, faces) = await (
        ui.FragmentProgram.fromAsset('shaders/plate.frag'),
        Future.wait([
          _drawn(front.paint, detail),
          _drawn(letters(ink).paint, detail, on: rubber),
          // Softened, so the letters' edges slope.
          _drawn(letters(_white).paint, detail, on: Colors.black, soft: 0.28),
        ]),
      ).wait;
      final shader = program.fragmentShader();
      for (final (i, face) in faces.indexed) {
        shader.setImageSampler(i, face, filterQuality: FilterQuality.low);
      }
      return LoadedPlate._(achievement, rubber, ink, shader, faces);
    } catch (e) {
      AppLogger.instance.warn('Achievements', 'plate not drawn', error: e);
      return null;
    }
  }

  /// What [paint] draws a hundred across, [on] a colour. It never leaves the
  /// graphics card: the shader reads what was drawn there.
  static Future<ui.Image> _drawn(
    void Function(Canvas, Size) paint,
    int detail, {
    Color? on,
    double soft = 0,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(detail / 100);
    const whole = Rect.fromLTWH(0, 0, 100, 100);
    if (on != null) canvas.drawRect(whole, Paint()..color = on);
    canvas.saveLayer(
      whole,
      Paint()
        ..imageFilter = soft == 0
            ? null
            : ui.ImageFilter.blur(sigmaX: soft, sigmaY: soft),
    );
    paint(canvas, whole.size);
    canvas.restore();
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(detail, detail);
    } finally {
      picture.dispose();
    }
  }

  /// Let go of what it holds: nothing draws it from here.
  void dispose() {
    _gone = true;
    turned.dispose();
    _shader.dispose();
    for (final face in _faces) {
      face.dispose();
    }
  }
}

/// [plate], turning: disposed of by what loaded it, once its page is closed.
class SpinningPlate extends StatefulWidget {
  final LoadedPlate plate;
  final double size;
  const SpinningPlate(this.plate, {super.key, required this.size});

  /// The plate between the small flat picture in a list and its page:
  /// turned to face us as it shrinks, and faded into the picture, so
  /// neither end jumps.
  static HeroFlightShuttleBuilder flight(LoadedPlate plate, double size) =>
      (context, flight, _, _, _) => FittedBox(
        child: SizedBox.square(
          dimension: size,
          child: AnimatedBuilder(
            animation: flight,
            builder: (context, _) {
              // 0 is the list's end, 1 the page's.
              final at = flight.value.clamp(0.0, 1.0);
              final Offset(dx: round, dy: tip) = plate._gone
                  ? Offset.zero
                  : plate.turned.value;
              final nearest = (round / (2 * math.pi)).round() * 2 * math.pi;
              // Square to us before it is near the list, where the picture
              // comes over it.
              const swap = 0.25;
              final turn = ((at - swap) / (1 - swap)).clamp(0.0, 1.0);
              return Stack(
                children: [
                  CustomPaint(
                    size: Size.square(size),
                    painter: PlatePainter(
                      plate,
                      turned: Offset(
                        nearest + (round - nearest) * turn,
                        tip * turn,
                      ),
                      pixel:
                          1 / (size * MediaQuery.devicePixelRatioOf(context)),
                    ),
                  ),
                  if (at < swap)
                    Opacity(
                      opacity: 1 - at / swap,
                      child: AchievementPlate(
                        plate.achievement,
                        earned: true,
                        size: size,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );

  @override
  State<SpinningPlate> createState() => _SpinningPlateState();
}

class _SpinningPlateState extends State<SpinningPlate>
    with SingleTickerProviderStateMixin {
  ValueNotifier<Offset> get _turned => widget.plate.turned;

  /// How fast it turns, from still, and the way it goes on: 1 or -1.
  double _speed = 0;
  double _way = -1;
  bool _held = false;
  Duration _last = Duration.zero;
  late final Ticker _ticker = createTicker(_tick);
  ModalRoute<Object?>? _route;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
    final moves = !lessMotion(context);
    if (moves && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    } else if (!moves) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    // It faces us until its page is open, and stays as it was as it closes.
    if (_held || !(_route?.animation?.isCompleted ?? true)) {
      return;
    }
    final idle = _way * _idle;
    _speed = idle + (_speed - idle) * math.exp(-dt / 1.1);
    final Offset(dx: round, dy: tip) = _turned.value;
    _turned.value = Offset(
      (round + _speed * dt) % (2 * math.pi),
      _lean + (tip - _lean) * math.exp(-dt / 0.6),
    );
  }

  void _drag(DragUpdateDetails d) {
    final r = widget.size * _radius;
    final Offset(dx: round, dy: tip) = _turned.value;
    _turned.value = Offset(
      round - d.delta.dx / r,
      (tip + d.delta.dy / r).clamp(-_mostLean, _mostLean),
    );
  }

  void _letGo(DragEndDetails d) {
    _held = false;
    final thrown = -d.velocity.pixelsPerSecond.dx / (widget.size * _radius);
    // Barely moving, it goes on the way it went.
    _speed = thrown.abs() < 0.2 ? 0 : thrown.clamp(-_fastest, _fastest);
    if (_speed != 0) _way = _speed.sign;
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return RawGestureDetector(
      gestures: {
        _Grab: GestureRecognizerFactoryWithHandlers<_Grab>(
          _Grab.new,
          (grab) => grab
            ..onDown = ((_) => _held = true)
            ..onUpdate = _drag
            ..onEnd = _letGo
            ..onCancel = (() => _held = false),
        ),
      },
      child: RepaintBoundary(
        child: ValueListenableBuilder(
          valueListenable: _turned,
          builder: (context, turned, _) => CustomPaint(
            size: Size.square(size),
            painter: PlatePainter(
              widget.plate,
              turned: turned,
              pixel: 1 / (size * MediaQuery.devicePixelRatioOf(context)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Takes the finger as it lands, so the page under it doesn't scroll.
class _Grab extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

/// [plate] as it is [turned].
class PlatePainter extends CustomPainter {
  final LoadedPlate plate;
  final Offset turned;

  /// How wide a pixel is, of the plate.
  final double pixel;

  const PlatePainter(this.plate, {required this.turned, required this.pixel});

  @override
  void paint(Canvas canvas, Size size) {
    if (plate._gone) return;
    for (final (i, value) in [
      size.width,
      size.height,
      pixel,
      turned.dx,
      turned.dy,
      plate.rubber.r,
      plate.rubber.g,
      plate.rubber.b,
    ].indexed) {
      plate._shader.setFloat(i, value);
    }
    canvas.drawRect(Offset.zero & size, Paint()..shader = plate._shader);
  }

  @override
  bool shouldRepaint(PlatePainter old) =>
      old.plate != plate || old.turned != turned || old.pixel != pixel;
}

/// The letters on the back, a hundred across: whose it is over the top,
/// the app's name under it, and what it weighs either side.
class _LettersPainter extends CustomPainter {
  final String name;
  final TextStyle style;
  const _LettersPainter(this.name, this.style);

  /// The middle of the ring they are in, and how much wider than the
  /// font's own they are.
  static const _middle = 30.0;
  static const _wide = 1.22;

  /// The most of the ring a name takes, over the top or under.
  static const _longest = 68.0;

  TextPainter _text(String text, double size) => TextPainter(
    text: TextSpan(
      text: text,
      style: style.copyWith(fontSize: size),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final weight = _text('45LB', 5.4);
    for (final word in [name.toUpperCase(), 'SCHLIFT']) {
      _round(canvas, word);
      canvas.save();
      canvas.translate(-_middle, 0);
      weight.paint(canvas, Offset(-weight.width / 2, -weight.height / 2));
      canvas.restore();
      // The next is the other way up.
      canvas.rotate(math.pi);
    }
    weight.dispose();
  }

  /// [word] over the top of the ring; a long one is smaller, to fit.
  void _round(Canvas canvas, String word) {
    var size = 11.5, gap = 1.3;
    List<TextPainter> spell() => [
      for (final l in word.characters) _text(l, size),
    ];
    double long(List<TextPainter> letters) =>
        letters.fold(-gap, (sum, l) => sum + l.width * _wide + gap);
    var letters = spell();
    final fit = _longest / long(letters);
    if (fit < 1) {
      for (final letter in letters) {
        letter.dispose();
      }
      size *= fit;
      gap *= fit;
      letters = spell();
    }
    var at = -long(letters) / 2;
    for (final letter in letters) {
      final width = letter.width * _wide;
      canvas.save();
      canvas.rotate((at + width / 2) / _middle);
      canvas.translate(0, -_middle);
      canvas.scale(_wide, 1);
      letter.paint(canvas, Offset(-letter.width / 2, -letter.height / 2));
      canvas.restore();
      at += width + gap;
      letter.dispose();
    }
  }

  @override
  bool shouldRepaint(_LettersPainter old) =>
      old.name != name || old.style != style;
}
