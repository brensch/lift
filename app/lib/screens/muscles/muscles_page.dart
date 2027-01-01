/// The last 7 days: the body on the left, as orange as each muscle was worked
/// and striped where it still recovers, and on the right the person's groups,
/// how full each is. A tap on one shows it in the list's place, and the pencil
/// turns the list into one to put in order.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../figure/figure_ink.dart' show figureInk;
import '../../figure/figure_moves.dart';
import '../../figure/figure_renderer.dart' show figureAsked, figureTone;
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/busy.dart';
import '../../logic/muscles.dart';
import '../../logic/say_error.dart';
import '../../providers/workout_provider.dart';
import '../../services/local_core.dart' show CoreException;
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/body/body_figure_picker.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/figure.dart';
import '../../widgets/week_bar.dart';
import '../reload_on_account_change.dart';
import 'group_editor.dart';
import 'group_panel.dart';
import 'groups_to_arrange.dart';

/// The page with its list open to be put in order.
Future<void> openGroupsToArrange(BuildContext context) => pushPage<void>(
  context,
  name: 'page/muscles',
  page: (_) => const MusclesPage(arranging: true),
);

class MusclesPage extends StatefulWidget {
  /// Opened to put the groups in order: going back leaves the page.
  final bool arranging;

  const MusclesPage({super.key, this.arranging = false});

  @override
  State<MusclesPage> createState() => _MusclesPageState();
}

class _MusclesPageState extends State<MusclesPage> with ReloadOnAccountChange {
  late bool _arranging = widget.arranging;

  /// The group shown in the list's place, and the muscle of it picked out.
  GetMuscleGroupResponse? _open;
  String? _focus;

  /// Whether a group is being read, to open.
  bool _opening = false;

  /// Whether there is no figure, so no colours to explain.
  bool _undrawn = FigureMoves.cannot;

  /// The list stays where it was while a group is open.
  final _list = ScrollController();

  @override
  void dispose() {
    _list.dispose();
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _show(String id) async {
    if (_opening) return;
    _opening = true;
    try {
      final read = await Busy.during(
        context.read<WorkoutProvider>().service.getMuscleGroup(id),
      );
      if (mounted) {
        setState(() {
          _open = read;
          _focus = null;
        });
      }
    } catch (e) {
      if (mounted) _say(sayError(e));
    } finally {
      _opening = false;
    }
  }

  /// The open group again, after a change here or on another phone.
  @override
  Future<void> reload() async {
    final id = _open?.group.id;
    if (id == null) return;
    try {
      final read = await context.read<WorkoutProvider>().service.getMuscleGroup(
        id,
      );
      if (!mounted || _open?.group.id != id) return;
      setState(() {
        _open = read;
        if (!read.group.muscles.contains(_focus)) _focus = null;
      });
    } catch (e) {
      if (!mounted || _open?.group.id != id) return;
      if (e is! CoreException || e.code != 'not_found') {
        return _say(sayError(e));
      }
      // It is no more. Whoever is changing it is told, and keeps what they
      // typed.
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
        _say(copy.muscleGroups.removedElsewhere);
      }
      _toList();
    }
  }

  Future<void> _edit(MuscleGroup group) async {
    await editMuscleGroup(context, group);
    if (mounted) await reload();
  }

  void _toList() => setState(() {
    _open = null;
    _focus = null;
    _arranging = false;
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.musclePage;
    final home = context.watch<WorkoutProvider>().home ?? GetHomeResponse();
    final inList = _open == null && !_arranging;
    return PopScope(
      canPop: inList || (widget.arranging && _arranging),
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _toList();
      },
      child: Scaffold(
        appBar: AppBar(
          title: PageTitle(_arranging ? c.edit : _open?.group.name ?? c.title),
          actions: [
            if (_arranging) ...[
              const AiButton(),
              TextButton(onPressed: _toList, child: Text(c.done)),
            ] else
              IconButton(
                tooltip: _open == null ? c.edit : copy.muscleGroups.edit,
                onPressed: () => switch (_open?.group) {
                  null => setState(() => _arranging = true),
                  final group => unawaited(_edit(group)),
                },
                icon: Icon(AppIcons.edit, size: t.size.title),
              ),
          ],
        ),
        // Text so large leaves no room for two columns.
        body: largeText(context)
            ? _arranging
                  ? const GroupsToArrange()
                  : ListView(
                      key: ValueKey(_open?.group.id),
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        _body(home, figureHeight(context, 0.4)),
                        Divider(height: 1, thickness: 1, color: t.hairline),
                        ..._right(home),
                      ],
                    )
            : _columns(home),
      ),
    );
  }

  Widget _columns(GetHomeResponse home) {
    final t = context.tokens;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = (box.maxWidth * 0.385).clamp(118.0, 190.0);
        // As tall as the body is in so wide a column, if there is room.
        final tall = math.min(wide * 2.5, math.max(200.0, box.maxHeight - 230));
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: wide,
              child: SingleChildScrollView(child: _body(home, tall)),
            ),
            VerticalDivider(width: 1, thickness: 1, color: t.hairline),
            Expanded(
              child: _arranging
                  ? const GroupsToArrange()
                  : ListView(
                      // Each group from its top; the list from where it was.
                      key: ValueKey(_open?.group.id),
                      controller: _open == null ? _list : null,
                      padding: const EdgeInsets.only(bottom: 24),
                      children: _right(home),
                    ),
            ),
          ],
        );
      },
    );
  }

  /// The body, what shapes it, and what its colours mean.
  Widget _body(GetHomeResponse home, double height) {
    final t = context.tokens;
    final c = copy.musclePage;
    final open = _open;
    final group = open?.group;
    final shown = open?.muscles ?? home.muscles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LiveFigure(
          // A group's as orange as its bar is long. One with nothing yet is
          // tinted, so the group shows where it is.
          shares: {
            for (final m in shown)
              m.id: group == null
                  ? m.level
                  : m.completion > 0
                  ? m.completion
                  : figureAsked,
          },
          striped: {
            for (final m in shown)
              if (m.hoursLeft > 0) m.id,
          },
          focus: _focus == null ? null : {_focus!},
          side: group == null
              ? FigureSide.front
              : sideOf(_focus == null ? group.muscles : [_focus!]),
          about: group?.id,
          label: group == null ? c.figure : '${group.name}. ${c.figure}',
          height: height,
          onFailed: () => setState(() => _undrawn = true),
        ),
        if (!_undrawn) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [BodyFigurePicker(), CakePicker()],
            ),
          ),
          Divider(height: 1, thickness: 1, color: t.hairline),
        ],
        if (_arranging)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              copy.muscleGroups.hint,
              style: TextStyle(
                fontSize: t.size.small,
                height: 1.4,
                color: t.muted,
              ),
            ),
          )
        else if (!_undrawn)
          const Padding(padding: EdgeInsets.all(12), child: _Legend()),
      ],
    );
  }

  List<Widget> _right(GetHomeResponse home) {
    final t = context.tokens;
    final c = copy.musclePage;
    if (_open case final open?) {
      return [
        MuscleGroupPanel(
          loaded: open,
          focus: _focus,
          onFocus: (muscle) => setState(() => _focus = muscle),
        ),
      ];
    }
    final tracked = [
      for (final standing in home.groups)
        if (Muscles.group(standing.id) case final group? when group.onHome)
          (group, standing),
    ];
    return [
      const SizedBox(height: 4),
      if (tracked.isEmpty)
        Padding(
          padding: const EdgeInsets.all(FlatSection.margin),
          child: Text(
            c.noGroups,
            style: TextStyle(fontSize: t.size.body, color: t.muted),
          ),
        ),
      for (final (group, standing) in tracked)
        _GroupRow(
          group: group,
          standing: standing,
          onTap: () => unawaited(_show(group.id)),
        ),
    ];
  }
}

/// One group: its name, the hours until it has recovered and how full it is,
/// over a bar of it.
class _GroupRow extends StatelessWidget {
  final MuscleGroup group;
  final GroupStanding standing;
  final VoidCallback onTap;

  const _GroupRow({
    required this.group,
    required this.standing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final resting = standing.hoursLeft > 0;
    return InkWell(
      key: Key('group-${group.id}'),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: groupRowHeight),
        padding: const EdgeInsets.symmetric(
          horizontal: FlatSection.margin,
          vertical: 7,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 5,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    group.shortName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: t.size.body,
                      fontWeight: t.weight.bold,
                      color: t.text,
                    ),
                  ),
                ),
                if (resting) ...[
                  const SizedBox(width: 6),
                  Text(
                    '${standing.hoursLeft}h',
                    style: t.mono(
                      TextStyle(fontSize: t.size.small, color: t.muted),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Text(
                  percentText(standing.completion),
                  style: t.mono(
                    TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.heavy,
                      color: t.text,
                    ),
                  ),
                ),
              ],
            ),
            WeekBar(share: standing.completion, striped: resting),
          ],
        ),
      ),
    );
  }
}

/// What the figure's orange means, end to end, and its stripes.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.musclePage;
    final ink = figureInk(context);
    final label = TextStyle(fontSize: t.size.caption, color: t.muted);
    final name = TextStyle(
      fontSize: t.size.small,
      fontWeight: t.weight.bold,
      color: t.text,
    );
    // The programme's most sets a week: where every muscle's orange is full.
    final most = [
      ...Muscles.standard,
      ...Muscles.groups,
    ].where((g) => !g.ownTarget).firstOrNull?.targetHigh;
    Widget box(Widget? child, [Gradient? gradient]) => Container(
      height: 9,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: t.brXs,
        border: Border.all(color: t.hairline),
        gradient: gradient,
      ),
      child: child,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(c.worked, style: name),
        box(
          null,
          // White for none, then as the muscles are coloured: a step up for
          // the first of it.
          LinearGradient(
            colors: [
              ink.paper,
              ink.paper,
              Color.lerp(ink.paper, ink.most, figureTone(0.001))!,
              ink.most,
            ],
            stops: const [0, 0.06, 0.06, 1],
          ),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(c.legendNone, style: label),
            Text(c.legendFull.replaceAll('{n}', '${most ?? 20}'), style: label),
          ],
        ),
        const SizedBox(height: 4),
        Text(c.recovering, style: name),
        box(const Stripes()),
        Text(c.legendHours, style: label),
      ],
    );
  }
}
