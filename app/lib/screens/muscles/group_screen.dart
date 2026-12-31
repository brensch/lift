/// One of the person's muscle groups opened up: how full its last 7 days
/// are, what each muscle in it got, and what those sets came from. A tap on
/// a muscle picks it out on the figure and in where the sets came from.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../figure/figure_moves.dart';
import '../../figure/figure_renderer.dart' show figureAsked;
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/exercises.dart';
import '../../logic/muscles.dart';
import '../../logic/rotation_text.dart' show joinList;
import '../../logic/say_error.dart';
import '../../providers/workout_provider.dart';
import '../../services/local_core.dart' show CoreException;
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/dialogs/weight_adjust_sheet.dart' show addLifts;
import '../../widgets/exercise_picker.dart';
import '../../widgets/figure.dart';
import '../../widgets/lift_guide.dart' show showLiftInfo;
import '../../widgets/week_bar.dart';
import '../open_loaded.dart';
import '../reload_on_account_change.dart';
import 'groups_screen.dart';

/// Open [id]'s page loaded ([openLoaded]).
Future<void> openMuscleGroup(BuildContext context, String id) => openLoaded(
  context,
  '/muscles/$id',
  () => context.read<WorkoutProvider>().service.getMuscleGroup(id),
);

class MuscleGroupScreen extends StatefulWidget {
  final String id;

  /// Already read ([openMuscleGroup]): shown from the first frame.
  final GetMuscleGroupResponse? loaded;

  const MuscleGroupScreen({super.key, required this.id, this.loaded});

  @override
  State<MuscleGroupScreen> createState() => _MuscleGroupScreenState();
}

class _MuscleGroupScreenState extends State<MuscleGroupScreen>
    with ReloadOnAccountChange {
  late GetMuscleGroupResponse? _loaded = widget.loaded;
  String? _error;

  /// The muscle picked out; none when null.
  String? _focus;

  /// Whether the group was taken away while this was open.
  bool _gone = false;

  /// Whether this page's editor of it is over it.
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    if (_loaded == null) reload();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // What was over this page has closed.
    if (_gone && (ModalRoute.isCurrentOf(context) ?? false)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _leave());
    }
  }

  /// Closes this page, and only this one: with another over it, once that
  /// has closed.
  void _leave() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context);
    }
  }

  /// The group is no more: there is nothing to show. Whoever is changing it
  /// is told, and keeps what they typed.
  void _removed() {
    if (_gone) return;
    _gone = true;
    if (_editing) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(copy.muscleGroups.removedElsewhere)),
        );
    }
    _leave();
  }

  Future<void> _edit(MuscleGroup group) async {
    _editing = true;
    await editMuscleGroup(context, group);
    _editing = false;
    if (mounted && !_gone) await reload();
  }

  @override
  Future<void> reload() async {
    try {
      final read = await context.read<WorkoutProvider>().service.getMuscleGroup(
        widget.id,
      );
      if (mounted) {
        setState(() {
          _loaded = read;
          if (!read.group.muscles.contains(_focus)) _focus = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (e is CoreException && e.code == 'not_found') return _removed();
      setState(() => _error = sayError(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.muscleGroups;
    final loaded = _loaded;
    if (loaded == null) {
      return FlatPage(
        title: muscleName(widget.id),
        child: _error == null
            ? const SizedBox.shrink()
            : Padding(
                padding: const EdgeInsets.all(FlatSection.margin),
                child: Text(_error!, style: TextStyle(color: t.muted)),
              ),
      );
    }
    final group = loaded.group;
    // As orange as its bar is long: full at this group's own target. One with
    // nothing yet is tinted, so the group shows where it is.
    final levels = {
      for (final m in loaded.muscles)
        m.id: m.completion > 0 ? m.completion : figureAsked,
    };
    final figure = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LiveFigure(
        shares: levels,
        focus: _focus == null ? null : {_focus!},
        // Turned to where the group is, whatever of it was worked.
        side: sideOf(_focus == null ? group.muscles : [_focus!]),
        label: '${group.name}. ${copy.musclePage.figure}',
        height: figureHeight(context, 0.34),
      ),
    );
    final pinned = pinsFigure(context);
    return Scaffold(
      appBar: AppBar(
        title: PageTitle(group.name),
        actions: [
          IconButton(
            tooltip: c.edit,
            onPressed: () => _edit(group),
            icon: Icon(AppIcons.edit, size: t.size.title),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (pinned) figure,
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                if (!pinned) figure,
                _head(loaded),
                if (loaded.shortOf.isNotEmpty)
                  FlatRow(
                    key: const Key('find-exercises'),
                    icon: AppIcons.search,
                    label: c.find,
                    onTap: () => _find(loaded.shortOf),
                  ),
                FlatHeading(c.each),
                if (!FigureMoves.cannot)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      FlatSection.margin,
                      0,
                      FlatSection.margin,
                      10,
                    ),
                    child: Text(
                      c.eachHint,
                      style: TextStyle(fontSize: t.size.small, color: t.muted),
                    ),
                  ),
                for (final m in _ordered(loaded)) _muscle(m, group),
                _how(group),
                FlatHeading(
                  _focus == null
                      ? c.from
                      : c.fromOne.replaceAll('{muscle}', Muscles.name(_focus!)),
                ),
                ..._sources(loaded),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// How full it is, and how long until it has recovered.
  Widget _head(GetMuscleGroupResponse loaded) {
    final t = context.tokens;
    final c = copy.muscleGroups;
    final standing = loaded.standing;
    final full = HeadStat(
      percentText(standing.completion),
      c.ofTarget.replaceAll('{n}', '${loaded.group.targetLow}'),
      size: t.size.display,
      color: t.primaryText,
    );
    final rest = standing.hoursLeft > 0
        ? HeadStat(
            '${standing.hoursLeft}h',
            c.recovering,
            end: !largeText(context),
          )
        : null;
    return FlatSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (largeText(context)) ...[
            full,
            if (rest != null) ...[const SizedBox(height: 14), rest],
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: full),
                if (rest != null) ...[const SizedBox(width: 16), rest],
              ],
            ),
          if (loaded.shortOf.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              _shortLine([for (final m in loaded.shortOf) m.muscle]),
              style: TextStyle(fontSize: t.size.body, color: t.text),
            ),
            if (_onlySquats(loaded)) ...[
              const SizedBox(height: 4),
              Text(
                c.adductorsHalf,
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ],
          ],
          if (loaded.muscles.every((m) => Muscles.of(m.id)?.deep ?? false)) ...[
            const SizedBox(height: 10),
            Text(
              c.allDeep,
              style: TextStyle(fontSize: t.size.small, color: t.muted),
            ),
          ],
        ],
      ),
    );
  }

  /// Least done first, then as the group has them.
  static List<MuscleStanding> _ordered(GetMuscleGroupResponse loaded) {
    final all = loaded.muscles.indexed.toList()
      ..sort((a, b) {
        final least = a.$2.sets.compareTo(b.$2.sets);
        return least != 0 ? least : a.$1.compareTo(b.$1);
      });
    return [for (final (_, m) in all) m];
  }

  /// Whether the adductors got only what a squat gives them: the big one
  /// worked, and none of those that take the leg inwards.
  static bool _onlySquats(GetMuscleGroupResponse loaded) {
    if (loaded.group.id != 'adductors') return false;
    final worked = {
      for (final m in loaded.muscles)
        if (m.sets > 0) m.id,
    };
    return worked.contains('adductor_magnus') &&
        !worked.any(
          const {'adductor_longus', 'adductor_brevis', 'gracilis'}.contains,
        );
  }

  /// "Short on: teres major, infraspinatus and teres minor.", what keeps it
  /// from being full most first.
  static String _shortLine(List<String> short) {
    final c = copy.muscleGroups;
    // One more is named, not counted.
    final named = short.length <= 4 ? short : short.take(3).toList();
    return c.shortOn.replaceAll(
      '{muscles}',
      joinList([
        for (final m in named) _within(Muscles.name(m)),
        if (named.length < short.length)
          c.shortMore.replaceAll('{n}', '${short.length - named.length}'),
      ]),
    );
  }

  /// A name inside a sentence: "teres major", but "VMO".
  static String _within(String name) =>
      name.length > 1 && name[1] == name[1].toUpperCase()
      ? name
      : '${name[0].toLowerCase()}${name.substring(1)}';

  /// The exercises that work the muscles [short] of sets: to add to the workout under way, or
  /// with none to look at.
  Future<void> _find(List<MuscleWeight> short) {
    final wp = context.read<WorkoutProvider>();
    return showExercisePicker(
      context: context,
      title: copy.muscleGroups.findTitle,
      shortOf: short,
      already: {for (final b in wp.exerciseBlocks) b.exercise},
      onAdd: wp.hasActiveWorkout
          ? (picked) => unawaited(addLifts(context, wp, picked))
          : null,
      next: wp.setOptions,
    );
  }

  Widget _muscle(MuscleStanding m, MuscleGroup group) {
    final t = context.tokens;
    final picked = m.id == _focus;
    final none = m.sets <= 0;
    final number = t.mono(
      TextStyle(
        fontSize: t.size.bodyLg,
        fontWeight: t.weight.bold,
        color: none ? t.muted : t.text,
      ),
    );
    return Semantics(
      selected: picked,
      child: Material(
        color: picked ? t.primary.withValues(alpha: 0.08) : Colors.transparent,
        child: InkWell(
          key: Key('group-muscle-${m.id}'),
          onTap: () => setState(() => _focus = picked ? null : m.id),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: FlatSection.margin,
              vertical: 12,
            ),
            decoration: BoxDecoration(border: RowLines(t.hairline)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        Muscles.name(m.id),
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                          color: none ? t.muted : t.text,
                        ),
                      ),
                    ),
                    if (m.hoursLeft > 0) ...[
                      const SizedBox(width: 12),
                      Text(
                        '${m.hoursLeft}h',
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.small,
                            fontWeight: t.weight.bold,
                            color: t.muted,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(width: 12),
                    Text(setsText(m.sets), style: number),
                  ],
                ),
                WeekBar(share: m.completion, fill: t.primary),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _how(MuscleGroup group) {
    final t = context.tokens;
    final c = copy.muscleGroups;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        12,
        FlatSection.margin,
        0,
      ),
      child: Text(
        (group.muscles.length == 1 ? c.howOne : c.how)
            .replaceAll('{group}', group.name)
            .replaceAll('{n}', '${group.targetLow}'),
        style: TextStyle(fontSize: t.size.small, height: 1.4, color: t.muted),
      ),
    );
  }

  /// The exercises behind the sets: with a muscle picked out, those that
  /// worked it, and what each counted for it.
  List<Widget> _sources(GetMuscleGroupResponse loaded) {
    final t = context.tokens;
    final c = copy.muscleGroups;
    double counted(GroupSource s) => s.counted
        .where((w) => w.muscle == _focus)
        .fold(0, (sum, w) => sum + w.sets);
    final from = [
      for (final s in loaded.from)
        if (_focus == null || counted(s) > 0) s,
    ];
    if (_focus != null) {
      from.sort((a, b) => counted(b).compareTo(counted(a)));
    }
    if (from.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
          child: Text(
            c.nothing,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
      ];
    }
    return [
      for (final s in from)
        FlatRow(
          label: exerciseName(s.exercise),
          subtitle: _focus != null
              ? _setsDone(s.setsDone)
              : [
                  for (final w in _mostFirst(s.counted).take(3))
                    '${Muscles.name(w.muscle)} ${setsText(w.sets)}',
                ].join(' · '),
          trailing: Text.rich(
            t.figuresIn(
              _focus != null ? setsText(counted(s)) : _setsDone(s.setsDone),
              TextStyle(
                fontSize: t.size.body,
                fontWeight: t.weight.bold,
                color: t.text,
              ),
            ),
          ),
          onTap: () => showLiftInfo(context, s.exercise),
        ),
    ];
  }

  static List<MuscleWeight> _mostFirst(List<MuscleWeight> counted) =>
      [...counted]..sort((a, b) => b.sets.compareTo(a.sets));

  static String _setsDone(int n) => n == 1
      ? copy.muscleGroups.fromSetsOne
      : copy.muscleGroups.fromSets.replaceAll('{n}', '$n');
}
