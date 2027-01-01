/// The page a finished workout's Share button opens, as Strava's is: a
/// card for each sticker the workout has, each a see-through story with
/// that one sticker on it, to save or copy and lay over a photo in the
/// story app itself. Each card has its own options (colour, which lift,
/// weights shown). Saved, copied or shared,
/// the picked card is drawn as for a 1080 × 1920 story, with nothing behind
/// it, and cut down to the sticker: the empty space round it would get in
/// the way of moving it about in the story app.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../logic/less_motion.dart';
import '../services/app_logger.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/group.pbenum.dart' show AppMoment;
import '../logic/achievements.dart';
import '../services/error_modal_service.dart';
import '../services/achievements_won.dart';
import '../services/image_saver.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/gym_bro/plate.dart';
import '../widgets/gym_bro/spinning_plate.dart';
import 'share_stickers.dart';
import 'spin_video.dart';
import 'record_stickers.dart';
import 'sticker_kinds.dart';
import 'sticker_wordmark.dart';
import 'share_workout.dart';
import 'trim_image.dart';

/// Open the share page for a finished workout. With [record] (a
/// [WorkoutRecord.key]) it opens on the records card showing that record
/// alone; with [achievement] (its key), on that one's card. One it won,
/// [achievement] or else the first, is there whole, as its plate, its words
/// and its plate turning, with [name], whose it is, on the back.
Future<void> openShareWorkout(
  BuildContext context,
  ShareWorkout workout, {
  required String name,
  String? record,
  String? achievement,
}) async {
  if (_openingShare) return;
  _openingShare = true;
  final LoadedPlate? plate;
  try {
    plate = switch (achievement ?? workout.achievements.firstOrNull) {
      final won? => await LoadedPlate.load(context, won, name: name),
      null => null,
    };
  } finally {
    _openingShare = false;
  }
  if (!context.mounted) return plate?.dispose();
  final route = MaterialPageRoute<void>(
    fullscreenDialog: true,
    settings: const RouteSettings(name: '/workout/:id/share'),
    builder: (_) => ShareScreen(
      workout: workout,
      record: record,
      achievement: achievement,
      plate: plate,
      name: name,
    ),
  );
  unawaited(Navigator.of(context).push(route));
  // Closed, and gone from the screen.
  await route.completed;
  WidgetsBinding.instance.addPostFrameCallback((_) => plate?.dispose());
}

/// Whether one is on its way: a second tap opens no second page.
bool _openingShare = false;

/// Open the share page for the achievement [key] by itself: all of it, its
/// plate, its words, or [plate] turning. Without [plate] (this phone draws
/// none) that one isn't offered. The caller keeps [plate], and disposes of it.
/// Any other of the [unlocked] can be picked there, all won by [name].
Future<void> openShareAchievement(
  BuildContext context,
  String key, {
  required LoadedPlate? plate,
  required String name,
  required List<String> unlocked,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    settings: const RouteSettings(name: '/gym-bro/achievement/share'),
    builder: (_) => ShareScreen(
      workout: ShareWorkout.achievement(key),
      achievement: key,
      plate: plate,
      name: name,
      unlocked: unlocked,
    ),
  ),
);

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

  /// The record it opens on ([WorkoutRecord.key]): the records card picked,
  /// with only that record on it. Null: the card last picked.
  final String? record;

  /// The achievement it opens on, as [record].
  final String? achievement;

  /// The plate of [achievement], or of the first the workout won, to make a
  /// video of. Null: none is offered.
  final LoadedPlate? plate;

  /// Whose they are, for the back of another one's plate.
  final String name;

  /// The achievements to pick from; null for those the workout won.
  final List<String>? unlocked;

  const ShareScreen({
    super.key,
    required this.workout,
    this.record,
    this.achievement,
    this.plate,
    this.name = '',
    this.unlocked,
  });

  @override
  State<ShareScreen> createState() => _ShareScreenState();
}

class _ShareScreenState extends State<ShareScreen> {
  static const _story = StoryCanvas.size;

  @override
  void initState() {
    super.initState();
    // Its own wobble each time it opens.
    newShareWobble();
  }

  late final List<StickerKind> _kinds = stickersFor(
    widget.workout,
    spins: widget.plate != null,
  );

  /// The record it opened on, when this workout set it.
  late final String? _record =
      widget.workout.records.any((r) => r.key == widget.record)
      ? widget.record
      : null;

  /// The achievement its cards show, and that one's plate, which is the
  /// page's own to dispose of once another is picked.
  late String? _achievement =
      widget.workout.achievements.contains(widget.achievement)
      ? widget.achievement
      : widget.workout.achievements.firstOrNull;
  late LoadedPlate? _plate = widget.plate;

  late final List<String> _unlocked =
      widget.unlocked ?? widget.workout.achievements;

  late StickerKind _picked =
      widget.achievement != null && _achievement == widget.achievement
      ? StickerKind.achievements
      : _record != null
      ? StickerKind.records
      : _kinds.contains(_lastPicked)
      ? _lastPicked!
      : _kinds.first;

  /// Options for this visit only, over the ones kept for the next workout:
  /// the records card showing just the record it opened on.
  late final Map<StickerKind, CardStyle> _visit = {
    if (_record case final record?)
      StickerKind.records: (_styles[StickerKind.records] ?? const CardStyle())
          .copyWith(
            hidden: {
              for (final r in widget.workout.records)
                if (r.key != record) r.key,
            },
          ),
  };
  final _pictures = <StickerKind, GlobalKey>{};
  final _moreButton = GlobalKey();
  ScrollController? _scroll;
  bool _busy = false;

  /// The video, made as soon as the page is open so it is there to save, and
  /// how much of it is.
  Future<File>? _video;
  final _filmed = ValueNotifier<double>(0);
  Animation<double>? _opening;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_plate == null || _opening != null) return;
    _opening = ModalRoute.of(context)?.animation?..addStatusListener(_opened);
    if (_opening?.status case final status?) _opened(status);
  }

  void _opened(AnimationStatus status) {
    // One that fails is made again, and said to have, when it is asked for.
    if (status.isCompleted) (_video ??= _film()).ignore();
  }

  @override
  void dispose() {
    _opening?.removeStatusListener(_opened);
    _filmed.dispose();
    _scroll?.dispose();
    if (_plate != widget.plate) _plate?.dispose();
    super.dispose();
  }

  CardStyle _style(StickerKind kind) =>
      _visit[kind] ?? _styles[kind] ?? const CardStyle();

  /// [style] on [kind]'s card, kept for the next workout too: all but
  /// which records this visit shows, which are this workout's.
  void _restyle(StickerKind kind, CardStyle style) => setState(() {
    if (_visit.containsKey(kind)) {
      _visit[kind] = style;
      _styles[kind] = style.copyWith(hidden: _styles[kind]?.hidden ?? const {});
    } else {
      _styles[kind] = style;
    }
  });

  /// [achievement] on all of its cards, once its plate is drawn: the last
  /// one asked for, if others were on their way.
  Future<void> _show(String achievement) async {
    _asked = achievement;
    final plate = _plate == null
        ? null
        : await LoadedPlate.load(context, achievement, name: widget.name);
    if (!mounted || _asked != achievement) return plate?.dispose();
    if (plate == null && _plate != null) {
      return ErrorModalService.showError(copy.share.failed);
    }
    final last = _plate;
    setState(() {
      _achievement = achievement;
      _plate = plate;
      _filmed.value = 0;
      _video = plate == null ? null : (_film()..ignore());
    });
    if (last != widget.plate) {
      WidgetsBinding.instance.addPostFrameCallback((_) => last?.dispose());
    }
  }

  String? _asked;

  void _pick(StickerKind kind) => setState(() => _picked = _lastPicked = kind);

  /// The workout as [kind]'s card shows it: its picked lift first, or for
  /// the barbell, a barbell lift when the highlight isn't one.
  ShareWorkout _workoutFor(StickerKind kind) {
    final w = widget.workout;
    if (kind.ofAchievement) return w.winning(_achievement!);
    var lift = _style(kind).lift;
    if (lift == null && kind == StickerKind.barbell) {
      final barbell = liftsFor(kind, w);
      if (!(w.highlight?.lift.barbell ?? false) && barbell.isNotEmpty) {
        lift = barbell.first.exercise;
      }
    }
    return w.featuring(lift).without(_style(kind).hidden);
  }

  /// The picked card's sticker as a see-through PNG no bigger than itself,
  /// and sharp enough to be blown up in a story ([RenderStickerBoundary.picture]).
  Future<File> _render() async {
    final boundary =
        _pictures[_picked]!.currentContext!.findRenderObject()!
            as RenderStickerBoundary;
    final image = await boundary.picture();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = await _cached(
      '${_picked.ofAchievement ? _achievement : widget.workout.id}'
      '-${_picked.name}.png',
    );
    await file.writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
    return file;
  }

  /// The file [name] goes in: under the cache's share/, where the phone's
  /// clipboard may read it.
  Future<File> _cached(String name) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/share');
    await dir.create(recursive: true);
    return File('${dir.path}/schlift-$name');
  }

  /// [act] with the busy spinner up and an error said if it fails.
  Future<void> _run(Future<void> Function() act) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await act();
    } catch (e) {
      AppLogger.instance.warn('Share', 'not shared', error: e);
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

  Future<void> _share(File file, String type) => SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: type)],
      text: copy.share.message,
      // Where an iPad's share popover points.
      sharePositionOrigin: _origin(),
    ),
  );

  Future<void> _sharePng(File file) => _share(file, 'image/png');

  /// The picked card's file, and what kind it is.
  Future<(File, String)> _made() async => _picked == StickerKind.spin
      ? (await _filmedVideo(), 'video/mp4')
      : (await _render(), 'image/png');

  Future<void> _save() => _run(() async {
    final won = context.read<AchievementsWon?>();
    final spin = _picked == StickerKind.spin;
    final (file, type) = await _made();
    // Where the phone can't put it in its photos itself, the share sheet's
    // own "Save image" does.
    if (!await ImageSaver.saveToPhotos(file)) {
      await _share(file, type);
    } else if (mounted) {
      _said(spin ? copy.share.videoSaved : copy.share.saved);
    }
    won?.did(AppMoment.APP_MOMENT_SAVED_SHARE);
  });

  Future<void> _copy() => _run(() async {
    final file = await _render();
    // Copied, the phone shows it on its own: nothing to say.
    if (!await ImageSaver.copy(file)) await _sharePng(file);
  });

  Future<void> _more() => _run(() async {
    final (file, type) = await _made();
    await _share(file, type);
  });

  /// The video, once it is made; made again if it couldn't be.
  Future<File> _filmedVideo() async {
    final video = _video ??= _film();
    try {
      return await video;
    } catch (_) {
      _video = null;
      rethrow;
    }
  }

  /// Its plate turning, as a video, unless the page closes or another is
  /// picked first.
  Future<File> _film() async {
    final plate = _plate!;
    final file = await _cached('${plate.achievement}.mp4');
    final made = await writeSpinVideo(
      plate,
      file,
      onProgress: (done) {
        final wanted = mounted && plate == _plate;
        if (wanted) _filmed.value = done;
        return wanted;
      },
    );
    if (!made) throw StateError('superseded');
    return file;
  }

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

  Future<void> _options(StickerKind kind) => pushPage<void>(
    context,
    page: (_) => _Options(
      kind: kind,
      workout: widget.workout,
      style: _style(kind),
      lift: _workoutFor(kind).highlight?.lift.exercise,
      onChanged: (style) => _restyle(kind, style),
      achievements: kind.ofAchievement ? _unlocked : const [],
      achievement: _achievement,
      onAchievement: _show,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // The phone's own inset under the buttons (its gesture bar), read from
    // the window itself so no padding taken off above hides it.
    final bottom = MediaQueryData.fromView(View.of(context)).viewPadding.bottom;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: copy.share.close,
          icon: const Icon(AppIcons.close),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: PageTitle(copy.share.title),
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, room) => GridView.builder(
                controller: _scroll ??= ScrollController(
                  initialScrollOffset: _opensAt(room.biggest),
                ),
                padding: const EdgeInsets.fromLTRB(
                  _side,
                  _above,
                  _side,
                  _below,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: _gap,
                  crossAxisSpacing: _gap,
                  childAspectRatio: _shape(room.biggest),
                ),
                itemCount: _kinds.length,
                itemBuilder: (context, i) => _card(t, _kinds[i]),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              color: t.background,
              border: RowLines(t.hairline, under: false),
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, bottom + 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          icon: _busy && _picked == StickerKind.spin
                              ? _progress(t)
                              : const Icon(AppIcons.download),
                          label: Text(copy.share.save),
                          onPressed: _busy ? null : _save,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(AppIcons.copy),
                          label: Text(copy.share.copy),
                          // No clipboard takes a video.
                          onPressed: _busy || _picked == StickerKind.spin
                              ? null
                              : _copy,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          key: _moreButton,
                          icon: const Icon(AppIcons.share),
                          label: Text(copy.share.more),
                          onPressed: _busy ? null : _more,
                        ),
                      ),
                      if (!widget.workout.alone)
                        Expanded(
                          child: TextButton.icon(
                            icon: const Icon(AppIcons.article),
                            label: Text(copy.share.file),
                            onPressed: _busy ? null : _file,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const _gap = 12.0;
  static const _side = 16.0;
  static const _above = 4.0;
  static const _below = 16.0;

  /// How far down the cards it opens: opened on a record, at the records
  /// card, which any achievements' cards come before.
  double _opensAt(Size room) {
    if (_record == null) return 0;
    final card = (room.width - 2 * _side - _gap) / 2 / _shape(room);
    final row = _kinds.indexOf(StickerKind.records) ~/ 2;
    final rows = (_kinds.length + 1) ~/ 2;
    final all = _above + rows * (card + _gap) - _gap + _below;
    return math.min(row * (card + _gap), math.max(0, all - room.height));
  }

  /// How wide a card is of its height: a story's shape, or for an
  /// achievement by itself, what shows all of its few in [room] at once,
  /// while that is tall enough for the longest.
  double _shape(Size room) {
    final story = _story.width / _story.height;
    if (!widget.workout.alone) return story;
    final wide = (room.width - 32 - _gap) / 2;
    final tall = (room.height - 20 - _gap) / 2;
    return tall <= 0 ? story : (wide / tall).clamp(story, 0.8);
  }

  /// How much of the video is made, for a tap that came before it was.
  Widget _progress(ThemeSpec t) => SizedBox.square(
    dimension: t.size.title,
    child: ValueListenableBuilder(
      valueListenable: _filmed,
      builder: (context, done, _) =>
          CircularProgressIndicator(value: done, strokeWidth: 2),
    ),
  );

  /// One card: its sticker on nothing, picked with a tap, its options
  /// from the button in its corner.
  Widget _card(ThemeSpec t, StickerKind kind) {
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
              color: picked ? t.primary : Colors.transparent,
              width: 3,
            ),
          ),
          child: ClipRRect(
            borderRadius: t.brMd,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // How to make a sticker of the moving one.
                if (kind == StickerKind.spin)
                  ColoredBox(
                    color: t.primary,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Text(
                        copy.share.cutout,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: t.size.body,
                          fontWeight: t.weight.heavy,
                          color: t.onPrimary,
                        ),
                      ),
                    ),
                  ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // The squares an image editor shows for nothing.
                      CustomPaint(painter: _Checks(t.clearDark, t.clearLight)),
                      if (kind == StickerKind.spin)
                        Center(child: _Spin(_plate!))
                      else
                        FittedBox(
                          // The empty ends of the story needn't show.
                          fit: widget.workout.alone
                              ? BoxFit.cover
                              : BoxFit.contain,
                          child: StickerBoundary(
                            key: _pictures.putIfAbsent(kind, GlobalKey.new),
                            child: SizedBox.fromSize(
                              size: _story,
                              child: _StoryCard(
                                kind: kind,
                                workout: _workoutFor(kind),
                                style: style,
                              ),
                            ),
                          ),
                        ),
                      // A record set, or an achievement won: said over its cards,
                      // as Strava says "new".
                      if (kind.ofAchievement ||
                          kind == StickerKind.records ||
                          kind == StickerKind.badge)
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: t.primary,
                              borderRadius: t.brXs,
                            ),
                            child: Text(
                              kind.ofAchievement
                                  ? copy.share.achievementTag
                                  : copy.share.recordTag,
                              style: TextStyle(
                                fontSize: t.size.body,
                                fontWeight: t.weight.heavy,
                                color: t.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      if (kind.inked || kind.weighs || kind.ofAchievement)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: IconButton(
                            tooltip: '${copy.share.options}: ${kind.label}',
                            visualDensity: VisualDensity.compact,
                            style: IconButton.styleFrom(
                              backgroundColor: t.scrim,
                              foregroundColor: t.onPrimary,
                            ),
                            icon: const Icon(AppIcons.settings),
                            onPressed: _busy
                                ? null
                                : () {
                                    _pick(kind);
                                    _options(kind);
                                  },
                          ),
                        ),
                      if (picked)
                        Positioned(
                          bottom: 10,
                          right: 10,
                          child: Container(
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: t.primary,
                            ),
                            padding: const EdgeInsets.all(3),
                            child: Icon(
                              AppIcons.check,
                              size: 18,
                              color: t.onPrimary,
                            ),
                          ),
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
}

/// A card's story: its one sticker where its options put it, and the
/// mark in the corner (unless the sticker carries its own).
class _StoryCard extends StatelessWidget {
  final StickerKind kind;
  final ShareWorkout workout;
  final CardStyle style;

  const _StoryCard({
    required this.kind,
    required this.workout,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    final ink = kind.inked ? style.ink : StickerInk.paper;
    final mark = Sticker(
      kind: StickerKind.wordmark,
      workout: workout,
      // The mark in the sticker's own colour, bare.
      ink: switch (ink) {
        StickerInk.dark => StickerInk.dark,
        StickerInk.orange => StickerInk.orange,
        _ => StickerInk.light,
      },
    );
    final sticker = Sticker(
      kind: kind,
      workout: workout,
      ink: ink,
      weights: style.weights,
      plates: style.plates,
      heart: style.heart,
      regions: style.regions,
      warmups: style.warmups,
      align: style.align,
      figures: style.figures,
    );
    // Along the story's edges: it is the size of the story inside its
    // margin.
    if (kind == StickerKind.edge) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 40),
        child: FittedBox(child: sticker),
      );
    }
    // In the middle: it's a sticker, put where it goes in the story app.
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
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
    );
  }
}

/// The video, as it plays: [plate] turning on its plain ground.
class _Spin extends StatefulWidget {
  final LoadedPlate plate;
  const _Spin(this.plate);

  @override
  State<_Spin> createState() => _SpinState();
}

class _SpinState extends State<_Spin> with SingleTickerProviderStateMixin {
  late final _round = AnimationController(vsync: this, duration: spinTime);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (lessMotion(context)) {
      _round.stop();
    } else if (!_round.isAnimating) {
      _round.repeat();
    }
  }

  @override
  void dispose() {
    _round.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 1,
    child: ColoredBox(
      color: widget.plate.ink,
      child: RepaintBoundary(
        child: LayoutBuilder(
          builder: (context, room) => AnimatedBuilder(
            animation: _round,
            builder: (context, _) => CustomPaint(
              size: room.biggest,
              painter: PlatePainter(
                widget.plate,
                turned: spinAt(_round.value),
                pixel:
                    1 /
                    (room.maxWidth * MediaQuery.devicePixelRatioOf(context)),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A card's options, changed as they're tapped.
class _Options extends StatefulWidget {
  final StickerKind kind;
  final ShareWorkout workout;
  final CardStyle style;

  /// The lift the card shows now.
  final String? lift;
  final ValueChanged<CardStyle> onChanged;

  /// The achievements to pick the one all their cards show from, and it.
  final List<String> achievements;
  final String? achievement;
  final ValueChanged<String> onAchievement;

  const _Options({
    required this.kind,
    required this.workout,
    required this.style,
    required this.lift,
    required this.onChanged,
    required this.achievements,
    required this.achievement,
    required this.onAchievement,
  });

  @override
  State<_Options> createState() => _OptionsState();
}

class _OptionsState extends State<_Options> {
  late CardStyle _style = widget.style;
  late String? _lift = widget.lift;
  late String? _achievement = widget.achievement;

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
    return FlatPage(
      title: kind.label,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (kind == StickerKind.barbell) ...[
              // The plates' own colours, or the whole bar in one: null is
              // the plates'.
              _heading(t, copy.share.colour),
              _chips<StickerInk?>(
                const [
                  null,
                  StickerInk.light,
                  StickerInk.dark,
                  StickerInk.orange,
                ],
                _style.plates ? null : _style.ink,
                (ink) => ink == null ? copy.share.plateColours : _inkName(ink),
                (ink) => _set(
                  ink == null
                      ? _style.copyWith(plates: true, ink: StickerInk.light)
                      : _style.copyWith(plates: false, ink: ink),
                ),
              ),
            ] else if (kind.inked) ...[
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
            // The one every achievement card shows.
            if (widget.achievements.isNotEmpty) ...[
              _heading(t, copy.share.achievements),
              for (final a in widget.achievements)
                if (achievementCopy(a) case (final name, _))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AchievementPlate(a, earned: true, size: 44),
                    title: Text(name),
                    selected: a == _achievement,
                    trailing: a == _achievement
                        ? Icon(AppIcons.check, color: t.primary)
                        : null,
                    onTap: () {
                      setState(() => _achievement = a);
                      widget.onAchievement(a);
                    },
                  ),
            ],
            // Each record the workout set, on or off the card.
            if (kind == StickerKind.records)
              for (final r in widget.workout.records)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(recordName(r.kind)),
                  subtitle: r.lift == null ? null : Text(r.lift!.name),
                  value: !_style.hidden.contains(r.key),
                  onChanged: (on) => _set(
                    _style.copyWith(
                      hidden: on
                          ? ({..._style.hidden}..remove(r.key))
                          : {..._style.hidden, r.key},
                    ),
                  ),
                ),
            if (kind == StickerKind.pills) ...[
              _heading(t, copy.share.align),
              _chips(
                const [
                  WrapAlignment.start,
                  WrapAlignment.center,
                  WrapAlignment.end,
                ],
                _style.align,
                (a) => switch (a) {
                  WrapAlignment.start => copy.share.alignLeft,
                  WrapAlignment.end => copy.share.alignRight,
                  _ => copy.share.alignCenter,
                },
                (a) => _set(_style.copyWith(align: a)),
              ),
            ],
            if (kind == StickerKind.heart)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.share.showFigures),
                value: _style.figures,
                onChanged: (v) => _set(_style.copyWith(figures: v)),
              ),
            if (kind == StickerKind.sets &&
                widget.workout.lifts.any((l) => l.warmups.isNotEmpty))
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.share.showWarmups),
                value: _style.warmups,
                onChanged: (v) => _set(_style.copyWith(warmups: v)),
              ),
            if (kind.weighs)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.share.showWeights),
                value: _style.weights,
                onChanged: (v) => _set(_style.copyWith(weights: v)),
              ),
            if (kind.beats && widget.workout.bpm.length > 1)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.share.showHeart),
                value: _style.heart,
                onChanged: (v) => _set(_style.copyWith(heart: v)),
              ),
            // The line shaded by lift: where there is a line to shade.
            if ((kind == StickerKind.heart ||
                    (kind == StickerKind.sets && _style.heart)) &&
                widget.workout.bpm.length > 1)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(copy.share.showLifts),
                value: _style.regions,
                onChanged: (v) => _set(_style.copyWith(regions: v)),
              ),
          ],
        ),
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
    const cell = 13.0;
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
