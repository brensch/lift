/// The 3D figure as the screens show it: [LiveFigure], the one that moves
/// and turns, on a page of its own (never two at a time, never in a list);
/// and [StillFigure], a picture of it, for lists and cards. Each muscle is as
/// orange as its share, 0 to 1. Whose body and the words around it are here,
/// so every place shows it the same.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../figure/figure_ink.dart' show FigureSide, figureShares;
import '../figure/figure_still.dart';
import '../figure/figure_view.dart';
import '../gen/copy.dart';
import '../logic/exercises.dart';
import '../logic/muscles.dart';
import '../providers/settings_provider.dart';
import '../theme/theme_spec.dart';
import 'body/body_face.dart';

export '../figure/figure_ink.dart' show FigureSide;

/// How tall a page's figure is: [share] of the screen, within reason.
double figureHeight(BuildContext context, double share) =>
    (MediaQuery.sizeOf(context).height * share).clamp(170, 400);

/// Whether a page keeps its figure in view over what scrolls: not where that
/// would leave the rest too little room (a small phone, or large text).
bool pinsFigure(BuildContext context) =>
    MediaQuery.sizeOf(context).height >= 600 && !largeText(context);

/// Text so large that what sits side by side has to go under.
bool largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) >= 16;

/// The side [muscles] are seen from: for those that can't be seen, what lies
/// over them.
FigureSide sideOf(Iterable<String> muscles) =>
    seenFromBehind(figureShares({for (final m in muscles) m: 1}, null))
    ? FigureSide.back
    : FigureSide.front;

String _bodyOf(BuildContext context) =>
    context.select<SettingsProvider?, String>((s) => s?.bodyFigure ?? 'm') ==
        'f'
    ? 'f'
    : 'm';

/// What [exercise] works, for a screen reader.
String worksText(CatalogExercise exercise) {
  final c = copy.liftInfo;
  String list(Iterable<MuscleShare> shares) {
    final names = [for (final w in shares) muscleName(w.muscle)];
    if (names.length < 2) return names.join();
    return c.joined
        .replaceAll('{first}', names.sublist(0, names.length - 1).join(', '))
        .replaceAll('{last}', names.last);
  }

  final main = list(exercise.weights.where((w) => w.sets >= 1));
  final helps = list(exercise.weights.where((w) => w.sets < 1));
  final said = main.isEmpty || helps.isEmpty ? c.works : c.worksHelped;
  return said
      .replaceAll('{exercise}', exercise.name)
      .replaceAll('{main}', main.isEmpty ? helps : main)
      .replaceAll('{helps}', helps);
}

/// The figure, turned by a drag, moving through [exercise]'s rep; standing
/// where there is none, or where its move isn't drawn yet.
class LiveFigure extends StatefulWidget {
  final String? exercise;

  /// Each small muscle's orange, by id.
  final Map<String, double> shares;

  /// The only muscles shown, in full.
  final Set<String>? focus;
  final FigureSide side;

  /// What it is, to a screen reader.
  final String label;
  final double height;

  const LiveFigure({
    super.key,
    this.exercise,
    this.shares = const {},
    this.focus,
    this.side = FigureSide.front,
    required this.label,
    required this.height,
  });

  @override
  State<LiveFigure> createState() => _LiveFigureState();
}

class _LiveFigureState extends State<LiveFigure> {
  bool _failed = false;

  /// How it is turned, said over the first one until it is touched.
  bool _hint = false;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider?>();
    if (settings == null || !settings.figureHint) return;
    _hint = true;
    unawaited(settings.figureHintSeen());
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: _failed
          ? Center(
              child: Text(
                copy.liftInfo.noPicture,
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            )
          : Semantics(
              // Said by itself, not run into the words beside it.
              container: true,
              image: true,
              label: widget.label,
              child: ExcludeSemantics(
                child: Listener(
                  onPointerDown: _hint
                      ? (_) => setState(() => _hint = false)
                      : null,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FigureView(
                        move: widget.exercise,
                        shares: widget.shares,
                        body: _bodyOf(context),
                        focus: widget.focus,
                        side: widget.side,
                        onFailed: () {
                          if (mounted) setState(() => _failed = true);
                        },
                      ),
                      if (_hint)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: IgnorePointer(
                            child: Text(
                              copy.liftInfo.figureHint,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: t.size.small,
                                color: t.muted,
                                backgroundColor: t.background,
                              ),
                            ),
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

/// A picture of the figure from one side, filling its box; [exercise] at the
/// hardest point of its rep, else standing.
class StillFigure extends StatelessWidget {
  final String? exercise;
  final Map<String, double> shares;
  final Set<String>? focus;
  final FigureSide side;

  /// Whose body, "m" or "f"; the person's when null.
  final String? body;

  /// Drawn over the head of one standing, seen from the front: the person's
  /// emoji. None when empty.
  final String face;

  /// A muscle to come in on, where it is a small one.
  final String? near;

  const StillFigure({
    super.key,
    this.exercise,
    this.shares = const {},
    this.focus,
    this.side = FigureSide.front,
    this.body,
    this.face = '',
    this.near,
  });

  @override
  Widget build(BuildContext context) {
    final still = FigureStill(
      move: exercise,
      shares: shares,
      focus: focus,
      side: side,
      body: body ?? _bodyOf(context),
      near: near,
    );
    if (face.isEmpty) return still;
    return LayoutBuilder(
      builder: (context, box) => Stack(
        clipBehavior: Clip.none,
        fit: StackFit.expand,
        children: [
          still,
          Positioned.fromRect(
            rect: standingHead(box.biggest),
            child: FittedBox(child: Text(face)),
          ),
        ],
      ),
    );
  }

  /// Where the standing figure's head is in a picture of this [size].
  /// The emoji is larger than the head, to cover it.
  static Rect standingHead(Size size) => Rect.fromCenter(
    center: Offset(size.width / 2, size.height * 0.075),
    width: size.height * 0.17,
    height: size.height * 0.17,
  );
}

/// The figure from the front and from the back, side by side: all of it that
/// can be seen at once.
class BothSides extends StatelessWidget {
  final Map<String, double> shares;
  final Set<String>? focus;
  final String? label;

  /// Whether the front wears the person's emoji, where they have it on.
  final bool face;

  /// A muscle the side it is seen from comes in on, where it is a small one.
  final String? near;

  const BothSides({
    super.key,
    this.shares = const {},
    this.focus,
    this.label,
    this.face = false,
    this.near,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    image: label != null,
    label: label,
    child: ExcludeSemantics(
      child: Row(
        children: [
          Expanded(
            child: StillFigure(
              shares: shares,
              focus: focus,
              face: face ? bodyFace(context) : '',
              near: _nearFrom(FigureSide.front),
            ),
          ),
          Expanded(
            child: StillFigure(
              shares: shares,
              focus: focus,
              side: FigureSide.back,
              near: _nearFrom(FigureSide.back),
            ),
          ),
        ],
      ),
    ),
  );

  String? _nearFrom(FigureSide side) =>
      near != null && sideOf([near!]) == side ? near : null;
}
