/// 2026 Huged: a year of training as pages, each a tap from the next, that
/// end on a card to share. Worked out on the phone; only who they trained
/// with is the server's, kept here from when it last said.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../services/app_logger.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/group.pb.dart';
import '../logic/busy.dart';
import '../logic/clock.dart';
import '../providers/auth_provider.dart';
import '../providers/multiplayer_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/workout_provider.dart';
import '../services/account_sync.dart';
import '../services/achievements_won.dart';
import '../services/error_modal_service.dart';
import '../services/grpc_client.dart';
import '../services/server_fill.dart';
import '../services/workout_service.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../theme/theme_spec.dart';
import '../widgets/gym_bro/spinning_plate.dart';
import 'art.dart';
import 'hidden.dart';
import 'pages.dart';
import 'year.dart';

/// The year there is to look back on at [now]: this one from December 20,
/// its numbers still moving, and the last one before that.
int hugedYear(DateTime now) =>
    now.month == DateTime.december && now.day >= 20 ? now.year : now.year - 1;

/// Whether Home shows it at [now]: December 20 to January 10.
bool hugedOnHome(DateTime now) =>
    hugedYear(now) == now.year ||
    now.month == DateTime.january && now.day <= 10;

/// How long the server is waited for: without it, what is kept here does.
const _patience = Duration(milliseconds: 900);

bool _opening = false;

/// Read [year] and open it, whole. Nothing opens for one without a workout.
Future<void> openHuged(BuildContext context, int year) async {
  if (_opening) return;
  _opening = true;
  try {
    final read = await Busy.during(_read(context, year));
    if (!context.mounted || read.workouts == 0) return;
    unawaited(
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          settings: const RouteSettings(name: '/huged'),
          builder: (_) => HugedScreen(read),
        ),
      ),
    );
  } catch (e) {
    AppLogger.instance.warn('Huged', 'not opened', error: e);
    ErrorModalService.showError(copy.share.failed);
  } finally {
    _opening = false;
  }
}

Future<HugedYear> _read(BuildContext context, int year) async {
  final service = context.read<WorkoutServiceWrapper>();
  final grpc = context.read<GrpcClient>();
  final mp = context.read<MultiplayerProvider>();
  final auth = context.read<AuthProvider>();
  final unit = context.read<SettingsProvider>().weightUnit;
  final connected = context.read<AccountSync>().connected;
  final sums = await service.getYear(year);
  final me = auth.userId ?? '';
  final (_, achievements) = await (
    connected
        ? ServerFill.rosters(service, grpc, sums.sessionIds, wait: _patience)
        : Future.value(false),
    connected ? _achievements(mp, me, year) : Future<List<String>?>.value(),
  ).wait;
  return HugedYear(
    year: year,
    name: auth.username ?? '',
    unit: unit,
    sums: sums,
    bros: HugedYear.brosOf(
      sums.sessionIds.isEmpty
          ? const []
          : await service.keptSessionRosters(sums.sessionIds),
    ),
    achievements: achievements,
    joinedAtMs: auth.createdAtMs,
  );
}

/// The achievements earned in [year] as the server has them, those that
/// take others too; null when it can't say.
Future<List<String>?> _achievements(
  MultiplayerProvider mp,
  String me,
  int year,
) async {
  try {
    final stats = await mp.gymBroStats(only: me).timeout(_patience);
    return [
      for (final Achievement(:key, :earnedAtMs) in stats.mine.achievements)
        if (earnedAtMs > 0 &&
            DateTime.fromMillisecondsSinceEpoch(earnedAtMs.toInt()).year ==
                year)
          key,
    ];
  } catch (e) {
    AppLogger.instance.warn('Huged', 'achievements not read', error: e);
    return null;
  }
}

class HugedScreen extends StatefulWidget {
  final HugedYear year;
  const HugedScreen(this.year, {super.key});

  @override
  State<HugedScreen> createState() => _HugedScreenState();
}

class _HugedScreenState extends State<HugedScreen> {
  late final List<HugedPage> _pages = HugedPage.of(widget.year);
  int _at = 0;
  bool _weights = false;
  bool _sharing = false;
  bool _drawingPicture = false;

  /// What of the page is shared.
  final _shared = GlobalKey();

  /// How long the page has been up.
  final _turned = Stopwatch()..start();
  final _shareButton = GlobalKey();

  /// The plates of the plates' page, drawn while the pages before it are
  /// read.
  final _plates = <String, LoadedPlate>{};
  bool _drawing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_drawing) return;
    _drawing = true;
    unawaited(_drawPlates());
  }

  Future<void> _drawPlates() async {
    for (final key in shownPlates(widget.year)) {
      if (!mounted) return;
      final plate = await LoadedPlate.load(
        context,
        key,
        name: widget.year.name,
        // As sharp as one this small shows.
        detail: 480,
      );
      if (plate == null) return;
      if (!mounted) return plate.dispose();
      setState(() => _plates[key] = plate);
    }
  }

  @override
  void dispose() {
    for (final plate in _plates.values) {
      plate.dispose();
    }
    super.dispose();
  }

  void _go(int to) {
    if (to < 0 || to >= _pages.length) return;
    // The page being drawn to share stays up until it is.
    if (_drawingPicture) return;
    _turned.reset();
    setState(() => _at = to);
  }

  void _back() => _go(_at - 1);
  void _next() => _go(_at + 1);

  /// The page they are on as a story, 1080 × 1920: the summary's card on
  /// its orange, any other page as it is, over the app's name.
  Future<File> _picture(BuildContext context, HugedPage page) async {
    const story = Size(1080, 1920);
    // The name's band at the foot; the card has it on it.
    final foot = page == HugedPage.summary ? 0.0 : 150.0;
    // Clear of what a story's app puts over the top of it.
    final head = page == HugedPage.summary ? 0.0 : 120.0;
    final margin = page == HugedPage.summary ? 132.0 : 0.0;
    final t = context.tokens;
    final ground = page.ground(widget.year, t.posters);
    final name = t.wordmark(
      TextStyle(fontSize: t.size.headlineLg, color: inkOn(context, ground)),
    );
    final animated = !MediaQuery.disableAnimationsOf(context);
    final left = Rise.settled - _turned.elapsed;
    // Not half way up the page.
    if (animated && left > Duration.zero) await Future<void>.delayed(left);
    final boundary =
        _shared.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final size = boundary.size;
    final scale = math.min(
      (story.width - margin) / size.width,
      (story.height - head - foot - margin) / size.height,
    );
    final drawn = await boundary.toImage(pixelRatio: scale);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(Offset.zero & story, Paint()..color = ground)
      ..drawImage(
        drawn,
        Offset(
          (story.width - drawn.width) / 2,
          head + (story.height - head - foot - drawn.height) / 2,
        ),
        Paint(),
      );
    if (foot > 0) {
      Jumbled.paint(
        canvas,
        copy.launch.name,
        name,
        Offset(story.width / 2, story.height - foot * 0.6),
      );
    }
    final picture = recorder.endRecording();
    final image = await picture.toImage(
      story.width.toInt(),
      story.height.toInt(),
    );
    picture.dispose();
    drawn.dispose();
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final dir = Directory('${(await getTemporaryDirectory()).path}/share');
    await dir.create(recursive: true);
    return File(
      '${dir.path}/schlift-huged-${widget.year.year}-${page.name}.png',
    ).writeAsBytes(png!.buffer.asUint8List(), flush: true);
  }

  /// Hand the page they are on to the phone's share sheet. [context] is
  /// inside the page's look.
  Future<void> _share(BuildContext context) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    final won = context.read<AchievementsWon?>();
    try {
      _drawingPicture = true;
      final file = await _picture(
        context,
        _pages[_at],
      ).whenComplete(() => _drawingPicture = false);
      if (!mounted) return;
      final button =
          _shareButton.currentContext?.findRenderObject() as RenderBox?;
      final shared = await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png')],
          text: copy.share.message,
          // Where an iPad's share popover points.
          sharePositionOrigin: button == null
              ? null
              : button.localToGlobal(Offset.zero) & button.size,
        ),
      );
      if (shared.status == ShareResultStatus.success) {
        won?.did(AppMoment.APP_MOMENT_SAVED_SHARE);
      }
    } catch (e) {
      // Closed before its picture was drawn.
      if (!mounted) return;
      AppLogger.instance.warn('Huged', 'not shared', error: e);
      ErrorModalService.showError(copy.share.failed);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  // The same whatever the app's page is in: it is made to be shown.
  @override
  Widget build(BuildContext context) => InLight(child: Builder(builder: _page));

  Widget _page(BuildContext context) {
    final t = context.tokens;
    final page = _pages[_at];
    final ground = page.ground(widget.year, t.posters);
    final ink = inkOn(context, ground);
    final deep = t.posters.deep(ground);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: deep ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Material(
        color: ground,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, room) {
              // Drawn as for a phone 390 across, and no less than 680 down,
              // then to size: a picture, whatever the phone's text size.
              const across = 390.0, least = 680.0;
              final scale = math.min(
                room.maxWidth / across,
                room.maxHeight / least,
              );
              // Anywhere on it turns the page, beside the picture too: back
              // on the left, as stories go.
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (tap) =>
                    tap.localPosition.dx < room.maxWidth * 0.28 && _at > 0
                    ? _back()
                    : _next(),
                onHorizontalDragEnd: (drag) {
                  final way = drag.primaryVelocity ?? 0;
                  if (way < -200) _next();
                  if (way > 200) _back();
                },
                child: FittedBox(
                  child: SizedBox(
                    width: across,
                    height: room.maxHeight / scale,
                    child: MediaQuery.withNoTextScaling(
                      child: DefaultTextStyle.merge(
                        style: TextStyle(color: ink),
                        child: _content(context, page, ink),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, HugedPage page, Color ink) {
    final c = copy.huged;
    final summary = page == HugedPage.summary;
    return Column(
      children: [
        _Bar(
          at: _at,
          of: _pages.length,
          ink: ink,
          shareButton: _shareButton,
          // The summary's own, at its foot, is the larger.
          onShare: summary ? null : () => _share(context),
        ),
        Expanded(
          child: Semantics(
            // Read aloud, a page's tap is said for what it does.
            onTapHint: summary ? null : c.next,
            customSemanticsActions: {
              if (_at > 0) CustomSemanticsAction(label: c.back): _back,
              if (!summary) CustomSemanticsAction(label: c.next): _next,
            },
            child: KeyedSubtree(
              key: ValueKey(page),
              child: summary
                  ? Padding(padding: _room, child: _summary(context, ink))
                  : _shareable(page),
            ),
          ),
        ),
      ],
    );
  }

  static const _room = EdgeInsets.fromLTRB(24, 12, 24, 24);

  /// [page], all of it in its picture but the cover's button.
  Widget _shareable(HugedPage page) => Column(
    children: [
      Expanded(
        child: RepaintBoundary(
          key: _shared,
          child: Padding(
            padding: _room,
            child: HugedPageBody(
              page: page,
              year: widget.year,
              plates: _plates,
            ),
          ),
        ),
      ),
      if (page == HugedPage.cover)
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: HugedGo(),
        ),
    ],
  );

  Widget _summary(BuildContext context, Color ink) {
    final t = context.tokens;
    final c = copy.huged;
    final words = t.buttonFont.style(
      fontSize: t.size.bodyLg,
      fontWeight: t.weight.bold,
    );
    final shape = RoundedRectangleBorder(borderRadius: t.brLg);
    const size = Size.fromHeight(54);
    return Column(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: RepaintBoundary(
                key: _shared,
                child: SizedBox(
                  width: 342,
                  child: HugedCard(widget.year, weights: _weights),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (widget.year.sums.volume > 0) ...[
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: size,
              foregroundColor: ink,
              side: BorderSide(color: ink, width: 2),
              shape: shape,
              textStyle: words,
            ),
            onPressed: () => setState(() => _weights = !_weights),
            child: Text(_weights ? c.weightsHide : c.weightsShow),
          ),
          const SizedBox(height: 10),
        ],
        FilledButton(
          key: _shareButton,
          style: FilledButton.styleFrom(
            minimumSize: size,
            backgroundColor: ink,
            foregroundColor: t.onPrimary,
            shape: shape,
            textStyle: words,
          ),
          onPressed: _sharing ? null : () => _share(context),
          child: Text(copy.share.button),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: ink, textStyle: words),
          onPressed: () => _go(0),
          child: Text(c.again),
        ),
      ],
    );
  }
}

/// How far through the pages they are, the page's share button, and the way
/// out.
class _Bar extends StatelessWidget {
  final int at;
  final int of;
  final Color ink;
  final Key shareButton;
  final VoidCallback? onShare;
  const _Bar({
    required this.at,
    required this.of,
    required this.ink,
    required this.shareButton,
    required this.onShare,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 24, right: 8, top: 4),
    child: Row(
      children: [
        for (var i = 0; i < of; i++)
          Expanded(
            child: Container(
              height: 4,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                color: ink.withValues(alpha: i <= at ? 1 : 0.25),
                borderRadius: context.tokens.brXs,
              ),
            ),
          ),
        if (onShare != null)
          IconButton(
            key: shareButton,
            tooltip: copy.share.button,
            onPressed: onShare,
            icon: Icon(AppIcons.share, color: ink),
          ),
        IconButton(
          tooltip: copy.huged.close,
          onPressed: () => Navigator.of(context).pop(),
          icon: Icon(AppIcons.close, color: ink),
        ),
      ],
    ),
  );
}

/// The way to it on Home, or a page of your own: a band the full width.
class HugedBand extends StatelessWidget {
  final int year;

  /// Puts it away; null where it stays.
  final VoidCallback? onDismiss;

  const HugedBand(this.year, {super.key, this.onDismiss});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.huged;
    final ink = t.posters.black;
    final sub = Text(
      c.cardSub,
      style: TextStyle(fontSize: t.size.small, height: 1.2, color: ink),
    );
    return Material(
      color: t.posters.orange,
      child: InkWell(
        onTap: () => openHuged(context, year),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      c.title.replaceAll('{year}', '$year'),
                      style: t
                          .wordmark(TextStyle(fontSize: t.size.bodyLg))
                          .copyWith(
                            fontWeight: t.weight.heavy,
                            height: 1.2,
                            color: ink,
                          ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Icon(AppIcons.forward, size: 20, color: ink),
                ],
              ),
            ),
            if (onDismiss case final onDismiss?)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 0, 10),
                      child: sub,
                    ),
                  ),
                  InkWell(
                    onTap: onDismiss,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 14, 10),
                      child: Text(
                        c.dismiss,
                        style: TextStyle(
                          fontSize: t.size.small,
                          fontWeight: t.weight.bold,
                          height: 1.2,
                          color: ink,
                        ),
                      ),
                    ),
                  ),
                ],
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 12, 10),
                child: sub,
              ),
          ],
        ),
      ),
    );
  }
}

/// [HugedBand] on Home while it is due, for an account with a workout in
/// the year.
class HugedOnHome extends StatefulWidget {
  const HugedOnHome({super.key});

  @override
  State<HugedOnHome> createState() => _HugedOnHomeState();
}

class _HugedOnHomeState extends State<HugedOnHome>
    with SingleTickerProviderStateMixin {
  /// From there to gone: it slides off to the side, and what is under it
  /// comes up into its place.
  late final _leaving = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 480),
  );
  late final _aside = Tween(begin: Offset.zero, end: const Offset(-1, 0))
      .animate(
        CurvedAnimation(
          parent: _leaving,
          curve: const Interval(0, 0.65, curve: Curves.easeInCubic),
        ),
      );
  late final _room = Tween(begin: 1.0, end: 0.0).animate(
    CurvedAnimation(
      parent: _leaving,
      curve: const Interval(0.45, 1, curve: Curves.easeInOutCubic),
    ),
  );

  /// The year read, and whether they trained in it.
  int? _read;
  bool _trained = false;
  bool _hidden = false;

  /// The Home it was read beside.
  Object? _home;

  Future<void> _look() async {
    final now = Clock.now();
    final year = hugedYear(now);
    if (!hugedOnHome(now)) return;
    final service = context.read<WorkoutServiceWrapper>();
    final who = context.read<AuthProvider?>()?.userId;
    try {
      final hidden = await HugedHidden.has(year, who);
      final sums = await service.getYear(year);
      if (!mounted) return;
      setState(() {
        _read = year;
        _trained = sums.startedAtMs.isNotEmpty;
        // Put away while this was read: it is on its way out.
        if (!_leaving.isAnimating) {
          _hidden = hidden;
          _leaving.value = 0;
        }
      });
    } catch (e) {
      AppLogger.instance.warn('Huged', 'not read for Home', error: e);
    }
  }

  Future<void> _dismiss(int year) async {
    if (_leaving.isAnimating) return;
    final who = context.read<AuthProvider?>()?.userId;
    final still = MediaQuery.disableAnimationsOf(context);
    unawaited(
      HugedHidden.hide(year, who).catchError((Object e) {
        AppLogger.instance.warn('Huged', 'not kept as put away', error: e);
      }),
    );
    if (!still) await _leaving.forward();
    if (mounted) setState(() => _hidden = true);
  }

  @override
  void dispose() {
    _leaving.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Home is read again whenever the account changes, on this phone (a
    // workout done, a history imported) or another: so is this.
    final home = context.select<WorkoutProvider, Object?>((wp) => wp.home);
    if (home != null && !identical(home, _home)) {
      _home = home;
      unawaited(_look());
    }
    final year = _read;
    if (!_trained || _hidden || year == null || !hugedOnHome(Clock.now())) {
      return const SizedBox.shrink();
    }
    return SizeTransition(
      sizeFactor: _room,
      alignment: Alignment.topCenter,
      child: SlideTransition(
        position: _aside,
        child: HugedBand(year, onDismiss: () => unawaited(_dismiss(year))),
      ),
    );
  }
}
