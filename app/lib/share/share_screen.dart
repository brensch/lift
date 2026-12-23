/// The page a finished workout's Share button opens, as Strava's is: a
/// card for each sticker the workout has, each a see-through story with
/// that one sticker on it, to save or copy and lay over a photo in the
/// story app itself. Each card has its own options (colour, which lift,
/// weights shown). Saved, copied or shared,
/// the picked card is drawn as for a 1080 × 1920 story, with nothing behind
/// it, and cut down to the sticker: the empty space round it would get in
/// the way of moving it about in the story app.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../gen/copy.dart';
import '../logic/achievements.dart';
import '../services/error_modal_service.dart';
import '../services/image_saver.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'share_stickers.dart';
import 'record_stickers.dart';
import 'sticker_kinds.dart';
import 'sticker_wordmark.dart';
import 'share_workout.dart';
import 'trim_image.dart';

/// Open the share page for a finished workout. With [record] (a
/// [WorkoutRecord.key]) it opens on the records card showing that record
/// alone; with [achievement] (its key), on the achievements card so.
Future<void> openShareWorkout(
  BuildContext context,
  ShareWorkout workout, {
  String? record,
  String? achievement,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    fullscreenDialog: true,
    settings: const RouteSettings(name: '/workout/:id/share'),
    builder: (_) =>
        ShareScreen(workout: workout, record: record, achievement: achievement),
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

  const ShareScreen({
    super.key,
    required this.workout,
    this.record,
    this.achievement,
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

  late final List<StickerKind> _kinds = stickersFor(widget.workout);

  /// The record it opened on, when this workout set it.
  late final String? _record =
      widget.workout.records.any((r) => r.key == widget.record)
      ? widget.record
      : null;

  /// The achievement it opened on, when this workout won it.
  late final String? _achievement =
      widget.workout.achievements.contains(widget.achievement)
      ? widget.achievement
      : null;

  late StickerKind _picked = _achievement != null
      ? StickerKind.achievements
      : _record != null
      ? StickerKind.records
      : _kinds.contains(_lastPicked)
      ? _lastPicked!
      : _kinds.first;

  /// Options for this visit only, over the ones kept for the next workout:
  /// the records card showing just the record it opened on, or the
  /// achievements card just the achievement.
  late final Map<StickerKind, CardStyle> _visit = {
    if (_achievement case final achievement?)
      StickerKind.achievements:
          (_styles[StickerKind.achievements] ?? const CardStyle()).copyWith(
            hidden: {
              for (final a in widget.workout.achievements)
                if (a != achievement) a,
            },
          ),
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
  bool _busy = false;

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
    // Copied, the phone shows it on its own: nothing to say.
    if (!await ImageSaver.copy(file)) await _sharePng(file);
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

  Future<void> _options(StickerKind kind) => pushPage<void>(
    context,
    page: (_) => _Options(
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
            child: GridView.builder(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: _story.width / _story.height,
              ),
              itemCount: _kinds.length,
              itemBuilder: (context, i) => _card(t, _kinds[i]),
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
                          icon: const Icon(AppIcons.download),
                          label: Text(copy.share.save),
                          onPressed: _busy ? null : _save,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(AppIcons.copy),
                          label: Text(copy.share.copy),
                          onPressed: _busy ? null : _copy,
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
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The squares an image editor shows for nothing.
                CustomPaint(painter: _Checks(t.clearDark, t.clearLight)),
                FittedBox(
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
                // A record set: said over its cards, as Strava says "new".
                if (kind == StickerKind.achievements ||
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
                        copy.share.wow,
                        style: TextStyle(
                          fontSize: t.size.body,
                          fontWeight: t.weight.heavy,
                          color: t.onPrimary,
                        ),
                      ),
                    ),
                  ),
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
                    onPressed: () {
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
                      child: Icon(AppIcons.check, size: 18, color: t.onPrimary),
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
            // Each achievement the workout won, on or off the card.
            if (kind == StickerKind.achievements)
              for (final a in widget.workout.achievements)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(achievementCopy(a)?.$1 ?? ''),
                  value: !_style.hidden.contains(a),
                  onChanged: (on) => _set(
                    _style.copyWith(
                      hidden: on
                          ? ({..._style.hidden}..remove(a))
                          : {..._style.hidden, a},
                    ),
                  ),
                ),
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
