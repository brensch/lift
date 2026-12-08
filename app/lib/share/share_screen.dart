/// The page a finished workout's Share button opens: a story to make, the
/// way Instagram's own editor works. A photo (from the camera or the
/// gallery), a colour or nothing behind; stickers of the workout from the
/// tray along the bottom, as many as wanted, each dragged, pinched and
/// turned into place, tapped for its options, dropped on the bin to go.
/// Share draws it at 1080 × 1920 and hands it to the phone's own share
/// sheet, which reaches every app installed (Instagram, WhatsApp,
/// Messages, TikTok) with nothing for any of them built here.
library;

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/settings_provider.dart';
import '../services/error_modal_service.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'share_stickers.dart';
import 'share_workout.dart';

/// Open the share page for a finished workout, with its records found
/// first (the lifts' histories, from the phone), so it opens whole.
Future<void> openShareWorkout(
  BuildContext context,
  ShareWorkout Function(GetExerciseProgressResponse? progress) build,
) async {
  GetExerciseProgressResponse? progress;
  try {
    progress = await context
        .read<WorkoutServiceWrapper>()
        .getExerciseProgress();
  } catch (e) {
    debugPrint('Share: no lift history, so no records: $e');
  }
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      settings: const RouteSettings(name: '/workout/:id/share'),
      builder: (_) => ShareScreen(workout: build(progress)),
    ),
  );
}

class ShareScreen extends StatefulWidget {
  final ShareWorkout workout;
  const ShareScreen({super.key, required this.workout});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

/// Where a sticker was when a gesture on it began.
class _Grab {
  final PlacedSticker sticker;
  final Offset at;
  final double scale;
  final double angle;

  /// Where the finger came down, in story units: the sticker keeps its
  /// place under it.
  final Offset from;

  /// The sticker's own size, unscaled: to shrink it to the bin's.
  final Size size;

  /// Where and how big the sticker is under the finger, away from the bin.
  Offset free;
  double freeScale;

  _Grab(this.sticker, this.from, this.size)
    : at = sticker.at,
      scale = sticker.scale,
      angle = sticker.angle,
      free = sticker.at,
      freeScale = sticker.scale;

  /// The same sticker held on after a finger came or went: from where it
  /// is now, under the fingers as they are now.
  _Grab.again(_Grab held, this.from)
    : sticker = held.sticker,
      size = held.size,
      at = held.free,
      scale = held.freeScale,
      angle = held.sticker.angle,
      free = held.free,
      freeScale = held.freeScale;
}

class _ShareScreenState extends State<ShareScreen>
    with SingleTickerProviderStateMixin {
  static const _story = StoryCanvas.size;

  /// Where the bin sits while a sticker is dragged, in story units.
  static const _bin = Offset(180, 588);

  /// How near the finger comes to the bin for it to take a sticker, and how
  /// far it goes to take it back out, in story units.
  static const _binReach = 52.0;
  static const _binLetGo = 72.0;

  /// The bin's width, and how much bigger it grows with a sticker on it.
  static const _binSize = 52.0;
  static const _binGrown = 1.25;

  /// How wide a sticker shrinks to in the bin: inside its circle.
  static const _inBin = 40.0;

  /// A sticker going into the bin (1) or back under the finger (0).
  late final AnimationController _pull = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..addListener(_follow);

  /// Each sticker's own size, read when it's picked up.
  final _sizes = <int, GlobalKey>{};

  final _canvas = GlobalKey();
  final _picture = GlobalKey();
  final _shareButton = GlobalKey();

  late final List<StickerKind> _kinds = stickersFor(widget.workout);
  late final List<PlacedSticker> _stickers = openingStickers(
    widget.workout,
    Backdrop.ground.ink,
  );

  Backdrop _backdrop = Backdrop.ground;
  File? _photo;
  PhotoFrame _frame = const PhotoFrame();

  _Grab? _grab;
  bool _overBin = false;
  PhotoFrame? _photoGrab;

  /// Where the finger came down on the photo, in story units.
  Offset? _photoFrom;

  /// The fingers on the story, where each is, in story units; and where
  /// the first of them came down.
  final _fingers = <int, Offset>{};
  Offset? _downAt;

  void _finger(PointerEvent e, {bool down = false, bool up = false}) {
    final at = _inStory(e.position);
    if (at == null) return;
    if (down && _fingers.isEmpty) _downAt = at;
    if (up) {
      _fingers.remove(e.pointer);
    } else {
      _fingers[e.pointer] = at;
    }
    // A finger more or one fewer while holding something: on from where
    // the fingers are now, so nothing jumps and no way is lost.
    if ((down || up) && _fingers.isNotEmpty) {
      final between =
          _fingers.values.reduce((a, b) => a + b) / _fingers.length.toDouble();
      final held = _grab;
      if (held != null) _grab = _Grab.again(held, between);
      if (_photoGrab != null) {
        _photoGrab = _frame;
        _photoFrom = between;
      }
    }
  }

  bool _busy = false;

  /// A new backdrop, and every bare sticker turned to the ink that reads
  /// on it.
  void _setBackdrop(Backdrop next) {
    final was = _backdrop.ink;
    setState(() {
      _backdrop = next;
      for (final s in _stickers) {
        if (s.ink == was) s.ink = next.ink;
      }
    });
  }

  /// The backdrop after this one, the photo among them once there is one.
  void _nextBackdrop() {
    final order = [
      Backdrop.ground,
      Backdrop.dark,
      Backdrop.orange,
      Backdrop.clear,
      if (_photo != null) Backdrop.photo,
    ];
    _setBackdrop(order[(order.indexOf(_backdrop) + 1) % order.length]);
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
        source: source,
        maxWidth: 2160,
        maxHeight: 2160,
      );
      if (picked == null) return;
      final file = File(picked.path);
      // Its shape, so it can be dragged as far as it goes and no further.
      final image = await decodeImageFromList(await file.readAsBytes());
      final aspect = image.width / image.height;
      image.dispose();
      if (!mounted) return;
      _photo = file;
      _frame = PhotoFrame(aspect: aspect);
      _setBackdrop(Backdrop.photo);
    } catch (e) {
      debugPrint('Share: no photo: $e');
      if (source == ImageSource.camera) {
        ErrorModalService.showError(copy.share.noCamera);
      }
    }
  }

  void _add(StickerKind kind) {
    setState(() {
      _stickers.add(
        PlacedSticker(
          // One past the highest: ids stay unique whatever was removed.
          id: _stickers.fold(0, (m, s) => math.max(m, s.id + 1)),
          kind: kind,
          ink: kind.inked ? _backdrop.ink : StickerInk.paper,
          at: _story.center(Offset.zero),
        ),
      );
    });
  }

  /// A point on the screen, in story units.
  Offset? _inStory(Offset global) {
    final box = _canvas.currentContext?.findRenderObject() as RenderBox?;
    return box?.globalToLocal(global);
  }

  /// How far outside a sticker a finger still takes it, in story units:
  /// a thin one is hard to land on.
  static const _reach = 12.0;

  /// The topmost sticker at [at] in the story, by where it is, how big
  /// and how turned: the whole of it, gaps between its words too.
  PlacedSticker? _stickerAt(Offset? at) {
    if (at == null) return null;
    for (final s in _stickers.reversed) {
      final box =
          _sizes[s.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      // The point in the sticker's own units, about its middle.
      final d = at - s.at;
      final c = math.cos(-s.angle), n = math.sin(-s.angle);
      final local = Offset(d.dx * c - d.dy * n, d.dx * n + d.dy * c) / s.scale;
      final reach = _reach / s.scale;
      if (local.dx.abs() <= box.size.width / 2 + reach &&
          local.dy.abs() <= box.size.height / 2 + reach) {
        return s;
      }
    }
    return null;
  }

  /// Fingers down, or one more or one fewer (which the gesture comes
  /// round again for): what they held they hold on to, from where they
  /// are now.
  void _touchStart(ScaleStartDetails d) {
    final now = _inStory(d.focalPoint);
    if (now == null) return;
    // A finger more or one fewer: what they hold was taken on from where
    // they were then ([_finger]).
    if (_grab != null || _photoGrab != null) return;
    // New: what's under the first finger, where it came down. One finger
    // moves it from there (the way it has already come too); two, from
    // between them.
    final down = _downAt ?? now;
    final from = d.pointerCount == 1 ? down : now;
    final s = _stickerAt(down);
    if (s != null) {
      _grabStart(s, from);
    } else if (_backdrop == Backdrop.photo && _photo != null) {
      _photoGrab = _frame;
      _photoFrom = from;
    }
  }

  void _touchMove(ScaleUpdateDetails d) {
    if (_grab != null) return _grabMove(d);
    final start = _photoGrab;
    final from = _photoFrom;
    final at = _inStory(d.focalPoint);
    if (start == null || from == null || at == null) return;
    setState(() => _frame = start.moved(at - from, d.scale, _story));
  }

  /// A finger up: the last one lets go.
  void _touchEnd(ScaleEndDetails d) {
    if (d.pointerCount > 0) return;
    if (_grab != null) _grabEnd();
    _photoGrab = null;
    _photoFrom = null;
  }

  void _grabStart(PlacedSticker s, Offset from) {
    setState(() {
      // What's being moved comes to the front.
      _stickers
        ..remove(s)
        ..add(s);
      final box =
          _sizes[s.id]?.currentContext?.findRenderObject() as RenderBox?;
      _grab = _Grab(s, from, box?.size ?? const Size(200, 100));
      _overBin = false;
      _pull.value = 0;
    });
  }

  void _grabMove(ScaleUpdateDetails d) {
    final g = _grab;
    final at = _inStory(d.focalPoint);
    if (g == null || at == null) return;
    var angle = g.angle + d.rotation;
    // Square again when it's nearly square, as Instagram does.
    final turns = angle / (math.pi / 2);
    if ((turns - turns.round()).abs() < 0.03) {
      angle = turns.round() * math.pi / 2;
    }
    // Over the bin it takes the sticker in: once the finger is near, and
    // until it's clearly away again, so it doesn't flicker at the edge.
    final near = (at - _bin).distance;
    // The mark is never binned.
    final overBin =
        g.sticker.kind != StickerKind.wordmark &&
        (_overBin ? near < _binLetGo : near < _binReach);
    if (overBin != _overBin) {
      if (overBin) {
        HapticFeedback.mediumImpact();
        _pull.forward();
      } else {
        _pull.reverse();
      }
    }
    _overBin = overBin;
    g
      ..free = g.at + (at - g.from)
      ..freeScale = (g.scale * d.scale).clamp(0.3, 4.0);
    g.sticker.angle = angle;
    _follow();
  }

  /// The held sticker where it is: under the finger, in the bin (shrunk to
  /// fit inside it), or on its way between.
  void _follow() {
    final g = _grab;
    if (g == null) return;
    final v = Curves.easeOutCubic.transform(_pull.value);
    final binned = _inBin / math.max(g.size.width, g.size.height);
    setState(() {
      g.sticker
        ..at = Offset.lerp(g.free, _bin, v)!
        ..scale = ui.lerpDouble(g.freeScale, binned, v)!;
    });
  }

  @override
  void dispose() {
    _pull.dispose();
    super.dispose();
  }

  void _grabEnd() {
    setState(() {
      final g = _grab;
      if (_overBin) {
        _stickers.remove(g?.sticker);
        _sizes.remove(g?.sticker.id);
        HapticFeedback.lightImpact();
      } else if (g != null) {
        // Let go on the way out of the bin: where the finger is.
        g.sticker
          ..at = g.free
          ..scale = g.freeScale;
      }
      _pull.stop();
      _pull.value = 0;
      _grab = null;
      _overBin = false;
    });
  }

  Future<void> _options(PlacedSticker s) async {
    final t = context.tokens;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheet) {
          void change(void Function() f) {
            setState(f);
            setSheet(() {});
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.kind.label,
                    style: TextStyle(
                      fontSize: t.size.title,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                  if (s.kind.inked) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final ink in StickerInk.values)
                          ChoiceChip(
                            label: Text(_inkName(ink)),
                            selected: s.ink == ink,
                            onSelected: (_) => change(() => s.ink = ink),
                          ),
                      ],
                    ),
                  ],
                  if (s.kind.weighs)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(copy.share.showWeights),
                      value: s.weights,
                      onChanged: (v) => change(() => s.weights = v),
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => change(() {
                            s
                              ..scale = 1
                              ..angle = 0;
                          }),
                          child: Text(copy.share.straighten),
                        ),
                      ),
                      // The mark stays.
                      if (s.kind != StickerKind.wordmark) ...[
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(AppIcons.delete),
                            label: Text(copy.share.remove),
                            onPressed: () {
                              setState(() => _stickers.remove(s));
                              Navigator.of(sheet).pop();
                            },
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _inkName(StickerInk ink) => switch (ink) {
    StickerInk.light => copy.share.inkLight,
    StickerInk.dark => copy.share.inkDark,
    StickerInk.paper => copy.share.inkPaper,
    StickerInk.orange => copy.share.inkOrange,
  };

  /// The story at full size (1080 × 1920), as a PNG.
  Future<File> _render() async {
    final boundary =
        _picture.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1080 / _story.width);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/schlift-${widget.workout.id}-'
      '${DateTime.now().millisecondsSinceEpoch}.png',
    );
    await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
    return file;
  }

  /// The workout as a TCX file, for Garmin Connect, Strava's upload and
  /// any app that imports one.
  Future<void> _shareFile() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await context.read<WorkoutServiceWrapper>().getWorkoutFile(
        widget.workout.id,
      );
      final dir = await getTemporaryDirectory();
      final out = File('${dir.path}/${file.fileName}');
      await out.writeAsString(file.tcx, flush: true);
      final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(out.path, mimeType: 'application/vnd.garmin.tcx+xml')],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (e) {
      debugPrint('Share: no file: $e');
      ErrorModalService.showError(copy.share.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await _render();
      final box = _shareButton.currentContext?.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: copy.share.message,
          // Where an iPad's share popover points.
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (e) {
      debugPrint('Share: $e');
      ErrorModalService.showError(copy.share.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final plateColor = context.watch<SettingsProvider>().plateColor;
    return Scaffold(
      // Darker than the story's own ground, so its edges show.
      backgroundColor: t.headingBand,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _story.width / _story.height,
                    child: _storyView(t, plateColor),
                  ),
                ),
              ),
            ),
            _tray(t, plateColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    tooltip: copy.share.camera,
                    iconSize: 28,
                    icon: const Icon(AppIcons.camera),
                    onPressed: () => _pickPhoto(ImageSource.camera),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    tooltip: copy.share.gallery,
                    iconSize: 28,
                    icon: const Icon(AppIcons.image),
                    onPressed: () => _pickPhoto(ImageSource.gallery),
                  ),
                  const SizedBox(width: 4),
                  IconButton.filledTonal(
                    tooltip: copy.share.file,
                    iconSize: 28,
                    icon: const Icon(AppIcons.download),
                    onPressed: _busy ? null : _shareFile,
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    key: _shareButton,
                    icon: const Icon(AppIcons.export),
                    label: Text(copy.share.send),
                    onPressed: _busy ? null : _share,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The story as it will be shared, with the page's own controls over it.
  Widget _storyView(ThemeSpec t, Color Function(double) plateColor) {
    final photo = _photo;
    return ClipRRect(
      borderRadius: t.brLg,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_backdrop == Backdrop.clear)
            CustomPaint(painter: _Checks(t.surfaceHigh, t.hint)),
          FittedBox(
            child: SizedBox.fromSize(
              key: _canvas,
              size: _story,
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  RepaintBoundary(
                    key: _picture,
                    child: SizedBox.fromSize(
                      size: _story,
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: [
                          Positioned.fill(child: _ground(t)),
                          if (_backdrop == Backdrop.photo && photo != null)
                            Positioned.fromRect(
                              rect: _frame.rect(_story),
                              child: Image.file(photo, fit: BoxFit.cover),
                            ),
                          for (final s in _stickers) _placed(s, plateColor),
                        ],
                      ),
                    ),
                  ),
                  if (_grab case final g?) ...[
                    if (g.sticker.kind != StickerKind.wordmark) _binView(t),
                    // The held sticker, over the bin it can go into.
                    _placed(g.sticker, plateColor, held: true),
                  ],
                  // Every finger on the story: on a sticker it holds it, and
                  // the fingers after hold it too, wherever they land; off
                  // them, they move the photo.
                  Positioned.fill(
                    // Its own key: the bin and the held sticker come in
                    // before it as a drag starts, and the drag must stay
                    // with this same detector.
                    key: const ValueKey('touch'),
                    // Where the first finger came down: a drag is only
                    // reported once it has moved a way, and what was under
                    // the finger is what it takes.
                    child: Listener(
                      onPointerDown: (e) => _finger(e, down: true),
                      onPointerMove: _finger,
                      onPointerUp: (e) => _finger(e, up: true),
                      onPointerCancel: (e) => _finger(e, up: true),
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        // Turned and sized from where the fingers came
                        // down, not from once they'd moved a way.
                        dragStartBehavior: DragStartBehavior.down,
                        onTapUp: (d) {
                          final s = _stickerAt(_inStory(d.globalPosition));
                          if (s != null) _options(s);
                        },
                        onScaleStart: _touchStart,
                        onScaleUpdate: _touchMove,
                        onScaleEnd: _touchEnd,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 8,
            left: 8,
            child: _RoundButton(
              icon: AppIcons.close,
              tooltip: copy.share.close,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: _RoundButton(
              icon: AppIcons.palette,
              tooltip: copy.share.background,
              onPressed: _nextBackdrop,
            ),
          ),
          if (_stickers.every((s) => s.kind == StickerKind.wordmark))
            IgnorePointer(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    copy.share.empty,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: t.size.bodyLg, color: t.muted),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _ground(ThemeSpec t) => switch (_backdrop) {
    Backdrop.ground => ColoredBox(color: t.background),
    Backdrop.dark => ColoredBox(color: t.text),
    Backdrop.orange => ColoredBox(color: t.primary),
    Backdrop.clear || Backdrop.photo => const SizedBox.shrink(),
  };

  /// A sticker in the story. While it's held it's drawn again over
  /// everything, the bin included ([held]), and unseen here.
  Widget _placed(
    PlacedSticker s,
    Color Function(double) plateColor, {
    bool held = false,
  }) => Positioned(
    key: ValueKey(s.id),
    left: s.at.dx,
    top: s.at.dy,
    child: FractionalTranslation(
      translation: const Offset(-0.5, -0.5),
      child: Transform.rotate(
        angle: s.angle,
        child: Transform.scale(
          scale: s.scale,
          child: Opacity(
            opacity: !held && identical(_grab?.sticker, s) ? 0 : 1,
            child: Sticker(
              key: held ? null : _sizes.putIfAbsent(s.id, GlobalKey.new),
              kind: s.kind,
              workout: widget.workout,
              ink: s.ink,
              weights: s.weights,
              plateColor: plateColor,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _binView(ThemeSpec t) => Positioned(
    left: _bin.dx - _binSize / 2,
    top: _bin.dy - _binSize / 2,
    child: Transform.scale(
      scale: ui.lerpDouble(
        1,
        _binGrown,
        Curves.easeOutBack.transform(_pull.value),
      )!,
      child: Container(
        width: _binSize,
        height: _binSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: t.scrim,
          border: Border.all(color: t.onPrimary, width: 2),
        ),
        child: Icon(AppIcons.delete, color: t.onPrimary),
      ),
    ),
  );

  Widget _tray(ThemeSpec t, Color Function(double) plateColor) => SizedBox(
    height: 104,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.all(12),
      itemCount: _kinds.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, i) {
        final kind = _kinds[i];
        return Tooltip(
          message: kind.label,
          child: Material(
            color: t.panel,
            borderRadius: t.brMd,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _add(kind),
              child: SizedBox(
                width: 80,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: FittedBox(
                    child: Sticker(
                      kind: kind,
                      workout: widget.workout,
                      ink: kind.inked ? StickerInk.dark : StickerInk.paper,
                      plateColor: plateColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// A control laid over the story: round, dark, light icon.
class _RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: t.scrim,
        foregroundColor: t.onPrimary,
      ),
      icon: Icon(icon),
    );
  }
}

class _Checks extends CustomPainter {
  final Color a;
  final Color b;
  _Checks(this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final pa = Paint()..color = a;
    final pb = Paint()..color = b;
    for (var y = 0; y * cell < size.height; y++) {
      for (var x = 0; x * cell < size.width; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * cell, y * cell, cell, cell),
          (x + y).isEven ? pa : pb,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Checks old) => old.a != a || old.b != b;
}
