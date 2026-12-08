/// The page a finished workout's Share button opens, as Strava's is: a
/// card for each sticker the workout has, each a see-through story with
/// that one sticker on it, to save or copy and lay over a photo in the
/// story app itself. Each card has its own options (colour, which lift,
/// weights shown, where it sits and how big). Saved, copied or shared,
/// the picked card is drawn at 1080 × 1920 with nothing behind it.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../providers/settings_provider.dart';
import '../services/error_modal_service.dart';
import '../services/image_saver.dart';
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

/// Each card's options as last left, and the card last picked: the next
/// workout shared starts from them.
final _styles = <StickerKind, CardStyle>{};
StickerKind? _lastPicked;

/// Forget them: for tests, each of which starts fresh.
@visibleForTesting
void resetShareCards() {
  _styles.clear();
  _lastPicked = null;
}

class ShareScreen extends StatefulWidget {
  final ShareWorkout workout;
  const ShareScreen({super.key, required this.workout});

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  static const _story = StoryCanvas.size;

  late final List<StickerKind> _kinds = stickersFor(widget.workout);
  late StickerKind _picked = _kinds.contains(_lastPicked)
      ? _lastPicked!
      : _kinds.first;
  final _pictures = <StickerKind, GlobalKey>{};
  final _moreButton = GlobalKey();
  bool _busy = false;

  CardStyle _style(StickerKind kind) => _styles[kind] ?? const CardStyle();

  void _restyle(StickerKind kind, CardStyle style) =>
      setState(() => _styles[kind] = style);

  void _pick(StickerKind kind) => setState(() => _picked = _lastPicked = kind);

  /// The workout as [kind]'s card shows it: its picked lift first, or for
  /// the barbell, a barbell lift when the highlight isn't one.
  ShareWorkout _workoutFor(StickerKind kind) {
    final w = widget.workout;
    var lift = _style(kind).lift;
    if (lift == null && kind == StickerKind.barbell) {
      final barbell = liftsFor(kind, w);
      if (!(w.highlight?.lift.barbell ?? false) && barbell.isNotEmpty) {
        lift = barbell.first.exercise;
      }
    }
    return w.featuring(lift);
  }

  /// The picked card at full size (1080 × 1920), see-through, as a PNG.
  Future<File> _render() async {
    final boundary =
        _pictures[_picked]!.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1080 / _story.width);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    // Under the cache's share/, where the phone's clipboard may read it.
    final dir = Directory('${(await getTemporaryDirectory()).path}/share');
    await dir.create(recursive: true);
    final file = File(
      '${dir.path}/schlift-${widget.workout.id}-${_picked.name}.png',
    );
    await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
    return file;
  }

  /// [act] with the busy spinner up and an error said if it fails.
  Future<void> _run(Future<void> Function() act) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await act();
    } catch (e) {
      debugPrint('Share: $e');
      ErrorModalService.showError(copy.share.failed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _said(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Rect? _origin() {
    final box = _moreButton.currentContext?.findRenderObject() as RenderBox?;
    return box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _sharePng(File file) => SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'image/png')],
      text: copy.share.message,
      // Where an iPad's share popover points.
      sharePositionOrigin: _origin(),
    ),
  );

  Future<void> _save() => _run(() async {
    final file = await _render();
    // Where the phone can't put it in its photos itself, the share sheet's
    // own "Save image" does.
    if (await ImageSaver.saveToPhotos(file)) {
      _said(copy.share.saved);
    } else {
      await _sharePng(file);
    }
  });

  Future<void> _copy() => _run(() async {
    final file = await _render();
    if (await ImageSaver.copy(file)) {
      _said(copy.share.copied);
    } else {
      await _sharePng(file);
    }
  });

  Future<void> _more() => _run(() async => _sharePng(await _render()));

  /// The workout as a TCX file, for Garmin Connect, Strava's upload and
  /// any app that imports one.
  Future<void> _file() => _run(() async {
    final file = await context.read<WorkoutServiceWrapper>().getWorkoutFile(
      widget.workout.id,
    );
    final dir = await getTemporaryDirectory();
    final out = File('${dir.path}/${file.fileName}');
    await out.writeAsString(file.tcx, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(out.path, mimeType: 'application/vnd.garmin.tcx+xml')],
        sharePositionOrigin: _origin(),
      ),
    );
  });

  Future<void> _options(StickerKind kind) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _Options(
      kind: kind,
      workout: widget.workout,
      style: _style(kind),
      lift: _workoutFor(kind).highlight?.lift.exercise,
      onChanged: (style) => _restyle(kind, style),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final plateColor = context.watch<SettingsProvider>().plateColor;
    return Theme(
      data: Theme.of(context).copyWith(
        colorScheme: Theme.of(
          context,
        ).colorScheme.copyWith(surface: t.text, onSurface: t.background),
      ),
      // Light status bar icons over the dark page.
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: t.text,
          body: SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    tooltip: copy.share.close,
                    color: t.background,
                    iconSize: 28,
                    icon: const Icon(AppIcons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                Expanded(
                  child: GridView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 14,
                      crossAxisSpacing: 14,
                      childAspectRatio: _story.width / _story.height,
                    ),
                    itemCount: _kinds.length,
                    itemBuilder: (context, i) =>
                        _card(t, _kinds[i], plateColor),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _Action(
                        icon: AppIcons.download,
                        label: copy.share.save,
                        onPressed: _busy ? null : _save,
                      ),
                      _Action(
                        icon: AppIcons.copy,
                        label: copy.share.copy,
                        onPressed: _busy ? null : _copy,
                      ),
                      _Action(
                        key: _moreButton,
                        icon: AppIcons.share,
                        label: copy.share.more,
                        onPressed: _busy ? null : _more,
                      ),
                      _Action(
                        icon: AppIcons.article,
                        label: copy.share.file,
                        onPressed: _busy ? null : _file,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// One card: its sticker on nothing, picked with a tap, its options
  /// from the button in its corner.
  Widget _card(
    ThemeSpec t,
    StickerKind kind,
    Color Function(double) plateColor,
  ) {
    final picked = kind == _picked;
    final style = _style(kind);
    return Semantics(
      key: ValueKey(kind),
      selected: picked,
      button: true,
      label: kind.label,
      child: GestureDetector(
        onTap: () => _pick(kind),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            borderRadius: t.brLg,
            border: Border.all(
              color: picked ? t.background : Colors.transparent,
              width: 3,
            ),
          ),
          child: ClipRRect(
            borderRadius: t.brMd,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Dark squares, as nothing shows in an image editor; white
                // stickers read on them as on most photos.
                CustomPaint(
                  painter: _Checks(
                    t.background.withValues(alpha: 0.14),
                    t.background.withValues(alpha: 0.26),
                  ),
                ),
                FittedBox(
                  child: RepaintBoundary(
                    key: _pictures.putIfAbsent(kind, GlobalKey.new),
                    child: SizedBox.fromSize(
                      size: _story,
                      child: _StoryCard(
                        kind: kind,
                        workout: _workoutFor(kind),
                        style: style,
                        plateColor: plateColor,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 4,
                  left: 4,
                  child: IconButton(
                    tooltip: '${copy.share.options}: ${kind.label}',
                    visualDensity: VisualDensity.compact,
                    style: IconButton.styleFrom(
                      backgroundColor: t.scrim,
                      foregroundColor: t.onPrimary,
                    ),
                    icon: const Icon(AppIcons.settings),
                    onPressed: () {
                      _pick(kind);
                      _options(kind);
                    },
                  ),
                ),
                if (picked)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: t.background,
                      ),
                      padding: const EdgeInsets.all(3),
                      child: Icon(AppIcons.check, size: 18, color: t.text),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A card's story: its one sticker where its options put it, and the
/// mark in the corner (unless the sticker carries its own).
class _StoryCard extends StatelessWidget {
  final StickerKind kind;
  final ShareWorkout workout;
  final CardStyle style;
  final Color Function(double) plateColor;

  const _StoryCard({
    required this.kind,
    required this.workout,
    required this.style,
    required this.plateColor,
  });

  @override
  Widget build(BuildContext context) {
    final ink = kind.inked ? style.ink : StickerInk.paper;
    final place = switch (style.place) {
      StickerPlace.top => Alignment.topCenter,
      StickerPlace.middle => Alignment.center,
      StickerPlace.bottom => Alignment.bottomCenter,
    };
    final mark = Sticker(
      kind: StickerKind.wordmark,
      workout: workout,
      // The mark in the sticker's own colour, bare.
      ink: switch (ink) {
        StickerInk.dark => StickerInk.dark,
        StickerInk.orange => StickerInk.orange,
        _ => StickerInk.light,
      },
      plateColor: plateColor,
    );
    final sticker = Sticker(
      kind: kind,
      workout: workout,
      ink: ink,
      weights: style.weights,
      plateColor: plateColor,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 72, 24, 72),
      child: Align(
        alignment: place,
        child: Transform.scale(
          scale: style.size.scale,
          alignment: place,
          // Never wider than the story.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: kind.marked
                ? sticker
                // The mark as part of the sticker, as Strava's is: a
                // heading over one that reads from the left, centred under
                // one that stands in the middle.
                : kind.markBelow
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      sticker,
                      const SizedBox(height: 14),
                      SizedBox(height: 34, child: FittedBox(child: mark)),
                    ],
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 42, child: FittedBox(child: mark)),
                      const SizedBox(height: 12),
                      sticker,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// A card's options, changed as they're tapped.
class _Options extends StatefulWidget {
  final StickerKind kind;
  final ShareWorkout workout;
  final CardStyle style;

  /// The lift the card shows now.
  final String? lift;
  final ValueChanged<CardStyle> onChanged;

  const _Options({
    required this.kind,
    required this.workout,
    required this.style,
    required this.lift,
    required this.onChanged,
  });

  @override
  State<_Options> createState() => _OptionsState();
}

class _OptionsState extends State<_Options> {
  late CardStyle _style = widget.style;
  late String? _lift = widget.lift;

  void _set(CardStyle style) {
    setState(() => _style = style);
    widget.onChanged(style);
  }

  static String _inkName(StickerInk ink) => switch (ink) {
    StickerInk.light => copy.share.inkLight,
    StickerInk.dark => copy.share.inkDark,
    StickerInk.paper => copy.share.inkPaper,
    StickerInk.orange => copy.share.inkOrange,
  };

  Widget _heading(ThemeSpec t, String text) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text(
      text,
      style: TextStyle(
        fontSize: t.size.body,
        fontWeight: t.weight.bold,
        color: t.muted,
      ),
    ),
  );

  Widget _chips<T>(
    List<T> values,
    T picked,
    String Function(T) name,
    ValueChanged<T> onPicked,
  ) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final v in values)
        ChoiceChip(
          label: Text(name(v)),
          selected: v == picked,
          onSelected: (_) => onPicked(v),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final kind = widget.kind;
    final lifts = kind.picksLift
        ? liftsFor(kind, widget.workout)
        : const <ShareLift>[];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              kind.label,
              style: TextStyle(
                fontSize: t.size.title,
                fontWeight: t.weight.heavy,
              ),
            ),
            if (kind.inked) ...[
              _heading(t, copy.share.colour),
              _chips(
                StickerInk.values,
                _style.ink,
                _inkName,
                (ink) => _set(_style.copyWith(ink: ink)),
              ),
            ],
            if (lifts.length > 1) ...[
              _heading(t, copy.share.lift),
              _chips(
                [for (final l in lifts) l.exercise],
                _lift,
                (e) => lifts.firstWhere((l) => l.exercise == e).name,
                (e) {
                  setState(() => _lift = e);
                  _set(_style.copyWith(lift: e));
                },
              ),
            ],
            _heading(t, copy.share.position),
            _chips(
              StickerPlace.values,
              _style.place,
              (p) => switch (p) {
                StickerPlace.top => copy.share.top,
                StickerPlace.middle => copy.share.middle,
                StickerPlace.bottom => copy.share.bottom,
              },
              (p) => _set(_style.copyWith(place: p)),
            ),
            _heading(t, copy.share.size),
            _chips(
              StickerSize.values,
              _style.size,
              (s) => switch (s) {
                StickerSize.small => copy.share.small,
                StickerSize.medium => copy.share.medium,
                StickerSize.large => copy.share.large,
              },
              (s) => _set(_style.copyWith(size: s)),
            ),
            if (kind.weighs)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.share.showWeights),
                value: _style.weights,
                onChanged: (v) => _set(_style.copyWith(weights: v)),
              ),
          ],
        ),
      ),
    );
  }
}

/// One of the round buttons under the cards, its name below it.
class _Action extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  const _Action({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      width: 84,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: label,
            onPressed: onPressed,
            iconSize: 28,
            style: IconButton.styleFrom(
              backgroundColor: t.background.withValues(alpha: 0.16),
              foregroundColor: t.background,
              disabledBackgroundColor: t.background.withValues(alpha: 0.08),
              fixedSize: const Size.square(64),
            ),
            icon: Icon(icon),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(fontSize: t.size.small, color: t.background),
          ),
        ],
      ),
    );
  }
}

/// The see-through squares behind a card, as image editors show nothing.
class _Checks extends CustomPainter {
  final Color a;
  final Color b;
  _Checks(this.a, this.b);

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 10.0;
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
