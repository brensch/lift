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
import '../figure/figure_moves.dart';
import '../figure/figure_still.dart';
import '../figure/figure_view.dart';
import '../gen/copy.dart';
import '../logic/exercises.dart';
import '../logic/muscles.dart';
import '../providers/settings_provider.dart';
import '../theme/theme_spec.dart';
import 'body/body_face.dart';
import 'common/flat.dart';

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

double _mixOf(BuildContext context) =>
    context.select<SettingsProvider?, double>((s) => s?.bodyMix ?? 0);

/// As [_mixOf], but going with the slider as it is moved.
double _mixSlid(BuildContext context) =>
    context.select<SettingsProvider?, double>((s) => s?.bodyMixSlid ?? 0);

/// What [exercise] works, for a screen reader.
String worksText(CatalogExercise exercise) {
  final c = copy.liftInfo;
  String list(Iterable<MuscleShare> shares) {
    final names = [
      for (final w in shares)
        Muscles.standardGroup(w.muscle)?.name ?? muscleName(w.muscle),
    ];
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

/// A picture of the figure, and what is there where it can't be drawn (an old
/// phone, or one out of memory): [instead], or nothing, its room closed up.
class FigureOr extends StatefulWidget {
  /// The picture, to call what it is given when it can't be drawn.
  final Widget Function(VoidCallback onFailed) figure;
  final Widget instead;

  const FigureOr({
    super.key,
    required this.figure,
    this.instead = const SizedBox.shrink(),
  });

  @override
  State<FigureOr> createState() => _FigureOrState();
}

class _FigureOrState extends State<FigureOr> {
  bool _failed = false;

  @override
  Widget build(BuildContext context) => _failed || FigureMoves.cannot
      ? widget.instead
      : widget.figure(() {
          if (mounted) setState(() => _failed = true);
        });
}

/// The figure, turned by a drag, moving through [exercise]'s rep; standing
/// where there is none, or where its move isn't drawn yet. It goes from one
/// side of the screen to the other, between two lines: give it no margins.
class LiveFigure extends StatefulWidget {
  final String? exercise;

  /// Each small muscle's orange, by id.
  final Map<String, double> shares;

  /// The only muscles shown, in full.
  final Set<String>? focus;
  final FigureSide side;

  /// How far from M (0) to F (1) its body is; the person's when null.
  final double? mix;

  /// What it is, to a screen reader.
  final String label;
  final double height;

  /// Called when it can't be drawn, which it says itself in a line.
  final VoidCallback? onFailed;

  const LiveFigure({
    super.key,
    this.exercise,
    this.shares = const {},
    this.focus,
    this.side = FigureSide.front,
    this.mix,
    required this.label,
    required this.height,
    this.onFailed,
  });

  @override
  State<LiveFigure> createState() => _LiveFigureState();
}

class _LiveFigureState extends State<LiveFigure> {
  bool _failed = FigureMoves.cannot;

  /// How it is turned, said over the first one until it is touched.
  String? _hint;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider?>();
    if (_failed || settings == null) return;
    // One that moves says that it can be stopped, the first time.
    if (FigureMoves.has(widget.exercise ?? '')) {
      if (!settings.figureMovesHint) return;
      _hint = copy.liftInfo.figureMovesHint;
      unawaited(settings.figureMovesHintSeen());
    } else if (settings.figureHint) {
      _hint = copy.liftInfo.figureHint;
      unawaited(settings.figureHintSeen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (_failed) {
      return Padding(
        padding: const EdgeInsets.all(FlatSection.margin),
        child: Text(
          copy.liftInfo.noPicture,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: t.size.small, color: t.muted),
        ),
      );
    }
    return Container(
      height: widget.height,
      width: double.infinity,
      // Over the picture, which would hide them.
      foregroundDecoration: BoxDecoration(border: RowLines(t.hairline)),
      child: Semantics(
        // Said by itself, not run into the words beside it.
        container: true,
        image: true,
        label: widget.label,
        child: ExcludeSemantics(
          child: Listener(
            onPointerDown: _hint == null
                ? null
                : (_) => setState(() => _hint = null),
            child: Stack(
              fit: StackFit.expand,
              children: [
                FigureView(
                  move: widget.exercise,
                  shares: widget.shares,
                  mix: widget.mix ?? _mixSlid(context),
                  focus: widget.focus,
                  side: widget.side,
                  onFailed: () {
                    if (!mounted) return;
                    setState(() => _failed = true);
                    widget.onFailed?.call();
                  },
                ),
                if (_hint case final hint?)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 6,
                    child: IgnorePointer(
                      child: Text(
                        hint,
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

  /// Drawn over the head of one standing, seen from the front: the person's
  /// emoji. None when empty.
  final String face;

  /// A muscle to come in on, where it is a small one.
  final String? near;

  /// Called when it can't be drawn ([FigureOr]).
  final VoidCallback? onFailed;

  const StillFigure({
    super.key,
    this.exercise,
    this.shares = const {},
    this.focus,
    this.side = FigureSide.front,
    this.face = '',
    this.near,
    this.onFailed,
  });

  @override
  Widget build(BuildContext context) {
    final still = FigureStill(
      move: exercise,
      shares: shares,
      focus: focus,
      side: side,
      mix: _mixOf(context),
      near: near,
      onFailed: onFailed,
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

  /// Called when either can't be drawn ([FigureOr]).
  final VoidCallback? onFailed;

  const BothSides({
    super.key,
    this.shares = const {},
    this.focus,
    this.label,
    this.face = false,
    this.near,
    this.onFailed,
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
              onFailed: onFailed,
            ),
          ),
          Expanded(
            child: StillFigure(
              shares: shares,
              focus: focus,
              side: FigureSide.back,
              near: _nearFrom(FigureSide.back),
              onFailed: onFailed,
            ),
          ),
        ],
      ),
    ),
  );

  String? _nearFrom(FigureSide side) =>
      near != null && sideOf([near!]) == side ? near : null;
}
