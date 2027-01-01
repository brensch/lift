/// How to do an exercise, for an account that counts by small muscles: what
/// it works, the figure doing it, what it is and its cues. The same from a
/// workout, the picker and its history page; and of one an assistant
/// proposes, before it is accepted.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/less_motion.dart';
import '../figure/figure_ink.dart' show figureHidden;
import '../figure/figure_moves.dart';
import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/muscles.dart';
import '../logic/say_error.dart';
import '../providers/workout_provider.dart';
import '../screens/home/template_editor.dart' show showTemplateEditor;
import '../screens/open_loaded.dart';
import '../screens/program/exercise_edit_screen.dart' show editExercise;
import '../screens/reload_on_account_change.dart';
import '../services/app_logger.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';
import 'dialogs/confirm_dialog.dart';
import 'exercise_finder.dart' show ExercisePicture, askedMuscle, exerciseSub;
import 'figure.dart';
import 'lift_guide.dart' show LiftSteps;

/// Exercises read whole, so a page that has read one opens with it.
final _read = <String, GetExerciseResponse>{};

/// [key] whole, its words and its family; kept for the page about to open,
/// with the figure ready to move.
Future<GetExerciseResponse> readExercise(
  BuildContext context,
  String key,
) async {
  final service = context.read<WorkoutProvider>().service;
  final figure = precacheFigure();
  final read = await service.getExercise(key);
  await figure;
  if (_read.length > 50) _read.clear();
  return _read[key] = read;
}

/// [readExercise] ahead of a page that shows it, which reads it itself when
/// this couldn't.
Future<void> readExerciseQuietly(BuildContext context, String key) async {
  try {
    await readExercise(context, key);
  } catch (e) {
    AppLogger.instance.warn('Exercise', 'not read ahead', error: e);
  }
}

/// Other ways to do [key], best first, as last read.
List<String> waysOf(String key) => _read[key]?.otherWays ?? const [];

/// What a page opened to choose an exercise has at its bottom: [label], for
/// any that [can] be chosen.
typedef ExerciseOffer = ({bool Function(String key) can, String label});

/// The page of [key], over the whole app but the workout bar. The exercise
/// chosen on it, or on one opened from it, where there is an [offer]. Of the
/// muscles [asked] for, the one it works most is said first.
Future<String?> showExerciseInfo(
  BuildContext context,
  String key, {
  ExerciseOffer? offer,
  Set<String> asked = const {},
}) async {
  try {
    final ready = await readyOnce(
      'lift-info',
      () => readExercise(context, key),
    );
    if (!ready) return null;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)
        ?..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(sayError(e))));
    }
    return null;
  }
  if (!context.mounted) return null;
  return pushPage<String>(
    context,
    root: true,
    name: 'lift-info',
    page: (_) => ExerciseInfoPage(exercise: key, offer: offer, asked: asked),
  );
}

/// The page of one someone proposes, as it would be.
Future<void> showProposedExercise(BuildContext context, ExerciseInfo would) =>
    pushPage<void>(
      context,
      root: true,
      name: 'lift-info',
      page: (_) => FlatPage(
        title: would.name,
        child: _Info(exercise: would),
      ),
    );

class ExerciseInfoPage extends StatefulWidget {
  final String exercise;

  final ExerciseOffer? offer;
  final Set<String> asked;

  const ExerciseInfoPage({
    super.key,
    required this.exercise,
    this.offer,
    this.asked = const {},
  });

  @override
  State<ExerciseInfoPage> createState() => _ExerciseInfoPageState();
}

class _ExerciseInfoPageState extends State<ExerciseInfoPage>
    with ReloadOnAccountChange {
  Future<void> _edit() async {
    await editExercise(context, exerciseKey: widget.exercise);
    if (!mounted) return;
    // Taken away: there is no page of it.
    if (ExerciseCatalog.all.every((e) => e.key != widget.exercise)) {
      return Navigator.pop(context);
    }
    await reload();
  }

  /// Changed here or on another phone. One taken away there stays as it was
  /// read: its words are no less true.
  @override
  Future<void> reload() async {
    await readExerciseQuietly(context, widget.exercise);
    if (mounted) setState(() {});
  }

  /// Theirs counted as the app's, called the same: asks, then its page.
  Future<void> _fold(String into) async {
    final c = copy.liftInfo;
    final sure = await confirmDialog(
      context,
      title: c.twinTitle.replaceAll('{name}', exerciseName(widget.exercise)),
      body: c.twinBody,
      confirm: c.twinConfirm,
      cancel: c.twinCancel,
    );
    if (!sure || !mounted) return;
    try {
      await context.read<WorkoutProvider>().sortExercise(widget.exercise, into);
      if (!mounted) return;
      Navigator.pop(context);
      await showExerciseInfo(context, into);
    } catch (e) {
      AppLogger.instance.error('Exercise', 'not moved', error: e);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(sayError(e))));
    }
  }

  /// Another way to do it, chosen from here: this page has done its job.
  Future<void> _others(List<String> ways) async {
    final chosen = await _openOthers(context, ways, widget.offer);
    if (chosen != null && mounted) Navigator.pop(context, chosen);
  }

  /// Whether it can go in one of their workouts: with one under way, that is
  /// the one to add to, from its own page.
  bool get _canAdd =>
      !context.read<WorkoutProvider>().hasActiveWorkout &&
      ExerciseCatalog.all.any((e) => e.key == widget.exercise);

  Widget _button(String label, VoidCallback onPressed, {required Key key}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          8,
          FlatSection.margin,
          16,
        ),
        child: FilledButton(key: key, onPressed: onPressed, child: Text(label)),
      );

  @override
  Widget build(BuildContext context) {
    final ways = waysOf(widget.exercise);
    final own = ExerciseCatalog.of(widget.exercise);
    final twin = own == null || own.builtin ? '' : own.twin;
    return FlatPage(
      key: const Key('lift-info'),
      title: exerciseName(widget.exercise),
      actions: [
        IconButton(
          tooltip: copy.exerciseEditor.editButton,
          onPressed: _edit,
          icon: Icon(AppIcons.edit, size: context.tokens.size.title),
        ),
      ],
      footer: switch (widget.offer) {
        final offer? when offer.can(widget.exercise) => _button(
          offer.label,
          () => Navigator.pop(context, widget.exercise),
          key: const Key('choose-exercise'),
        ),
        null when _canAdd => _button(
          copy.liftInfo.addTo,
          () => _addTo(context, widget.exercise),
          key: const Key('add-to-workout'),
        ),
        _ => null,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExerciseInfoBody(
            key: ValueKey(_read[widget.exercise]),
            exercise: widget.exercise,
            asked: widget.asked,
          ),
          if (twin.isNotEmpty) ...[
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                border: RowLines(context.tokens.hairline, under: false),
              ),
              child: FlatRow(
                key: const Key('fold-twin'),
                label: copy.liftInfo.twin,
                subtitle: copy.liftInfo.twinSub,
                onTap: () => _fold(twin),
              ),
            ),
          ],
          if (ways.isNotEmpty) ...[
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                border: RowLines(context.tokens.hairline, under: false),
              ),
              child: FlatRow(
                label: copy.liftInfo.others,
                subtitle: ways.length == 1
                    ? exerciseName(ways.first)
                    : copy.liftInfo.othersSub
                          .replaceAll('{name}', exerciseName(ways.first))
                          .replaceAll('{n}', '${ways.length - 1}'),
                onTap: () => _others(ways),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Their workouts, to add [exercise] to one: its editor opens with it in, to
/// save there.
Future<void> _addTo(BuildContext context, String exercise) async {
  final wp = context.read<WorkoutProvider>();
  final c = copy.liftInfo;
  final picked = await pushPage<(WorkoutTemplate?,)>(
    context,
    root: true,
    name: 'page/add-to-workout',
    page: (page) => FlatPage(
      title: c.addToTitle.replaceAll('{exercise}', exerciseName(exercise)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final w in wp.templates)
            if (w.exercises.contains(exercise))
              FlatRow(label: w.name, subtitle: c.addToHas)
            else
              FlatRow(
                label: w.name,
                subtitle: w.exercises.map(exerciseShortName).join(', '),
                onTap: () => Navigator.pop(page, (w,)),
              ),
          FlatRow(
            icon: AppIcons.add,
            label: c.addToNew,
            onTap: () => Navigator.pop(page, (null,)),
          ),
        ],
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  final saved = await showTemplateEditor(
    context,
    template: picked.$1,
    provider: wp,
    adding: exercise,
  );
  if (saved == null || !context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(c.addedTo.replaceAll('{workout}', saved))),
    );
}

/// Other ways to do it: each to its own page. The one chosen on one.
Future<String?> _openOthers(
  BuildContext context,
  List<String> ways,
  ExerciseOffer? offer,
) => pushPage<String>(
  context,
  root: true,
  name: 'page/other-ways',
  page: (page) => FlatPage(
    title: copy.liftInfo.others,
    scrolls: false,
    child: ListView.builder(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: ways.length,
      itemBuilder: (context, i) {
        final e = ExerciseCatalog.of(ways[i]);
        return FlatRow(
          label: exerciseName(ways[i]),
          subtitle: e == null ? null : exerciseSub(e),
          trailing: e == null ? null : ExercisePicture(exercise: e),
          onTap: () async {
            final chosen = await showExerciseInfo(
              context,
              ways[i],
              offer: offer,
            );
            if (chosen != null && page.mounted) {
              Navigator.pop(page, chosen);
            }
          },
        );
      },
    ),
  ),
);

/// [_Info] of an exercise by its key: as it was read for the page, or read
/// here where the page hadn't.
class ExerciseInfoBody extends StatefulWidget {
  final String exercise;
  final Set<String> asked;

  const ExerciseInfoBody({
    super.key,
    required this.exercise,
    this.asked = const {},
  });

  @override
  State<ExerciseInfoBody> createState() => _ExerciseInfoBodyState();
}

class _ExerciseInfoBodyState extends State<ExerciseInfoBody> {
  late ExerciseInfo? _exercise = _read[widget.exercise]?.exercise;

  /// The list's exercise this was read for: another once the lists are read
  /// again, as they are after an edit.
  late CatalogExercise? _listed = ExerciseCatalog.of(widget.exercise);

  @override
  void initState() {
    super.initState();
    if (_exercise == null) _load();
  }

  /// Reads it again when it may have been edited, on a page over this one.
  void _follow() {
    final listed = context.select<WorkoutProvider, CatalogExercise?>(
      (_) => ExerciseCatalog.of(widget.exercise),
    );
    if (identical(listed, _listed)) return;
    _listed = listed;
    scheduleMicrotask(() {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    try {
      final read = await readExercise(context, widget.exercise);
      if (mounted) setState(() => _exercise = read.exercise);
    } catch (e) {
      // A partner's own exercise isn't in this account: nothing to show.
      AppLogger.instance.warn('Exercise', 'not read', error: e);
    }
  }

  @override
  Widget build(BuildContext context) {
    _follow();
    return switch (_exercise) {
      final exercise? => _Info(exercise: exercise, asked: widget.asked),
      null => const SizedBox.shrink(),
    };
  }
}

/// What it works as pills, the figure, and its words. A tap on a pill shows
/// that group alone on the figure, and each of its muscles by name.
class _Info extends StatefulWidget {
  final ExerciseInfo exercise;

  /// The muscles it was found for: the one it works most is said first.
  final Set<String> asked;

  const _Info({required this.exercise, this.asked = const {}});

  @override
  State<_Info> createState() => _InfoState();
}

/// A group, or a muscle in none of them, and how much it is worked.
typedef _Pill = ({String name, double sets, List<MuscleShare> muscles});

class _InfoState extends State<_Info> {
  late final _exercise = CatalogExercise.from(widget.exercise);
  int? _picked;

  /// Whether there is no figure, so nothing hidden on it.
  bool _undrawn = FigureMoves.cannot;

  late final List<_Pill> _pills = () {
    final trains = _exercise.trains;
    final pills = <_Pill>[
      for (final w in _exercise.weights)
        (
          name: Muscles.standardGroup(w.muscle)?.name ?? muscleName(w.muscle),
          sets: w.sets,
          muscles: [
            for (final m in trains)
              if (Muscles.standardGroup(w.muscle)?.muscles.contains(m.muscle) ??
                  false)
                m,
          ],
        ),
    ];
    final outside = Muscles.outside(Muscles.standard).toSet();
    final found = askedMuscle(_exercise, widget.asked);
    pills.addAll([
      for (final m in trains)
        // In none of the groups and hardly worked, it isn't worth a pill.
        if (outside.contains(m.muscle) &&
            m.muscle != found?.muscle &&
            !_little(m.sets))
          (name: Muscles.name(m.muscle), sets: m.sets, muscles: [m]),
    ]);
    bool main(_Pill p) => p.sets >= Amount.main.sets;
    return [
      if (found != null)
        (name: Muscles.name(found.muscle), sets: found.sets, muscles: [found]),
      ...pills.where(main),
      ...pills.where((p) => !main(p) && !_little(p.sets)),
      ...pills.where((p) => _little(p.sets)),
    ];
  }();

  static bool _little(double sets) => sets < Amount.helps.sets;

  /// Whether those hardly worked have a pill each, not one for them all.
  bool _all = false;

  /// How many go in that one: none where it would save no room.
  int get _folded {
    final little = _pills.skip(1).where((p) => _little(p.sets)).length;
    return _all || little < 2 ? 0 : little;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final words = TextStyle(
      fontSize: t.size.bodyLg,
      height: 1.4,
      color: t.text,
    );
    final picked = _picked == null ? null : _pills[_picked!];
    final description = _exercise.description.trim();
    final form = _exercise.form.trim();
    final shares = {for (final w in _exercise.trains) w.muscle: w.sets};
    // Over a workout its bar takes some of the screen.
    final short = MediaQuery.viewPaddingOf(context).bottom > 60;
    final pills = [
      if (_pills.isNotEmpty) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final (i, p) in _pills.take(_pills.length - _folded).indexed)
              _pill(
                p.name,
                amountText(p.sets),
                on: i == _picked,
                onTap: () => _picked = i == _picked ? null : i,
              ),
            if (_folded > 0)
              _pill(
                copy.liftInfo.more.replaceAll('{n}', '$_folded'),
                Amount.bit.label.toLowerCase(),
                onTap: () => _all = true,
              ),
          ],
        ),
      ],
      // The muscles of the pill tapped, and what each is worked.
      AnimatedSize(
        duration: lessMotion(context)
            ? Duration.zero
            : const Duration(milliseconds: 150),
        alignment: Alignment.topLeft,
        child: picked == null
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  amountsLine([
                    for (final m in picked.muscles) (_named(m.muscle), m.sets),
                  ]),
                  style: TextStyle(fontSize: t.size.small, color: t.muted),
                ),
              ),
      ),
    ];
    // All but the figure keeps to the margins.
    Widget inset(List<Widget> children) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
    // So large that the pills would fill the page: the figure first.
    final under = largeText(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!under) inset(pills),
        const SizedBox(height: 12),
        LiveFigure(
          exercise: _exercise.key,
          shares: shares,
          focus: picked == null
              ? null
              : {for (final m in picked.muscles) m.muscle},
          side: picked == null
              ? (seenFromBehind(shares) ? FigureSide.back : FigureSide.front)
              : sideOf([for (final m in picked.muscles) m.muscle]),
          label: worksText(_exercise),
          height: figureHeight(context, short ? 0.36 : 0.46),
          onFailed: () => setState(() => _undrawn = true),
        ),
        inset([
          if (figureHidden(shares) case final hidden
              when hidden.isNotEmpty && !_undrawn)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                copy.liftInfo.hidden.replaceAll(
                  '{muscles}',
                  hidden.map(Muscles.name).join(', '),
                ),
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ),
          if (under) ...pills,
          const SizedBox(height: 12),
          if (description.isNotEmpty)
            Text(description, style: words.copyWith(color: t.muted)),
          if (description.isNotEmpty && form.isNotEmpty)
            const SizedBox(height: 12),
          if (form.isNotEmpty) LiftSteps(form, style: words),
          if (description.isEmpty && form.isEmpty)
            Text(copy.liftInfo.noWords, style: words.copyWith(color: t.muted)),
        ]),
      ],
    );
  }

  static String _named(String muscle) {
    final name = Muscles.name(muscle);
    final said = name.toLowerCase().contains('deep');
    if (said || !(Muscles.of(muscle)?.deep ?? false)) return name;
    return name.endsWith(')')
        ? copy.liftInfo.deepToo.replaceAll(
            '{muscle}',
            name.substring(0, name.length - 1),
          )
        : copy.liftInfo.deep.replaceAll('{muscle}', name);
  }

  Widget _pill(
    String name,
    String amount, {
    required VoidCallback onTap,
    bool on = false,
  }) {
    final t = context.tokens;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(onTap),
        // Taller to the finger than to the eye.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Container(
            constraints: const BoxConstraints(minHeight: 32),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: on ? t.surfaceHigh : null,
              borderRadius: t.brSm,
              border: Border.all(color: on ? t.outline : t.hairline),
            ),
            child: Text.rich(
              TextSpan(
                text: name,
                children: [
                  TextSpan(
                    text: '  $amount',
                    style: TextStyle(color: t.muted),
                  ),
                ],
              ),
              style: TextStyle(
                fontSize: t.size.small,
                fontWeight: t.weight.bold,
                color: t.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
