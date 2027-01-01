/// The person's muscle groups to put in order, and to track or not: the right
/// of the Last 7 days page while it is edited.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../logic/less_motion.dart';
import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/muscles.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/dialogs/confirm_dialog.dart';
import 'group_editor.dart';

/// The groups as the list shows them: those tracked, then the rest.
typedef _Split = ({List<MuscleGroup> home, List<MuscleGroup> others});

/// How tall a group's row is, with its bar or to be dragged.
const double groupRowHeight = 49;

/// The list to drag: the groups tracked, the rest under them, and a new one
/// at the end. A tap opens one's editor.
class GroupsToArrange extends StatefulWidget {
  const GroupsToArrange({super.key});

  @override
  State<GroupsToArrange> createState() => _GroupsToArrangeState();
}

class _GroupsToArrangeState extends State<GroupsToArrange> {
  /// What was dragged, shown until the core's answer replaces it.
  _Split? _changed;
  bool _busy = false;

  final _scroll = ScrollController();

  /// The one just made, lit until it has been seen.
  String? _lit;
  final _litRow = GlobalKey();
  Timer? _unlit;

  @override
  void dispose() {
    _scroll.dispose();
    _unlit?.cancel();
    super.dispose();
  }

  Future<void> _add() async {
    final made = await editMuscleGroup(context, null);
    if (made == null || !mounted) return;
    setState(() => _lit = made);
    _unlit?.cancel();
    _unlit = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _lit = null);
    });
    await _showLit();
  }

  /// Down the list until its row is there: only rows near the screen are
  /// built.
  Future<void> _showLit() async {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    while (mounted) {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted || !_scroll.hasClients) return;
      if (_litRow.currentContext case final row? when row.mounted) {
        return Scrollable.ensureVisible(
          row,
          alignment: 0.5,
          duration: lessMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 250),
        );
      }
      final at = _scroll.position;
      if (at.pixels >= at.maxScrollExtent) return;
      _scroll.jumpTo(
        math.min(at.maxScrollExtent, at.pixels + at.viewportDimension),
      );
    }
  }

  Future<void> _run(List<Map<String, Object?>> edits) async {
    if (_busy || edits.isEmpty) return;
    setState(() => _busy = true);
    await sendGroups(context, edits);
    if (mounted) {
      setState(() {
        _busy = false;
        _changed = null;
      });
    }
  }

  /// A row dragged elsewhere: over the line between the two it is tracked,
  /// under it not.
  void _reorder(_Split shown, int from, int to) {
    final rows = <MuscleGroup?>[...shown.home, null, ...shown.others];
    final moved = rows.removeAt(from);
    if (moved == null || _busy) return;
    rows.insert(to, moved);
    final line = rows.indexOf(null);
    final next = (
      home: rows.sublist(0, line).nonNulls.toList(),
      others: rows.sublist(line + 1).nonNulls.toList(),
    );
    setState(() => _changed = next);
    _run([
      moveOf(moved.id, next.home, next.others),
      if (moved.onHome != to < line)
        {'set': 'muscle_groups[${moved.id}].on_home', 'value': to < line},
    ]);
  }

  Future<void> _reset() async {
    final c = copy.muscleGroups;
    final sure = await confirmDialog(
      context,
      title: c.resetTitle,
      body: c.resetBody,
      confirm: c.resetConfirm,
      cancel: c.cancel,
      destructive: true,
    );
    if (sure) {
      await _run([
        {'unset': 'muscle_groups'},
      ]);
    }
  }

  /// Whether they are other than the app's own.
  static bool get _own {
    final (now, apps) = (Muscles.groups, Muscles.standard);
    return now.length != apps.length ||
        now.indexed.any((g) => g.$2.id != apps[g.$1].id || g.$2.changed);
  }

  Widget _row(MuscleGroup g, int index) => AnimatedContainer(
    key: ValueKey(g.id),
    duration: const Duration(milliseconds: 300),
    color: g.id == _lit
        ? context.tokens.primary.withValues(alpha: 0.16)
        : context.tokens.primary.withValues(alpha: 0),
    child: _groupRow(g, index),
  );

  Widget _groupRow(MuscleGroup g, int index) {
    final t = context.tokens;
    return InkWell(
      key: g.id == _lit ? _litRow : null,
      onTap: () => editMuscleGroup(context, g),
      child: Container(
        constraints: const BoxConstraints(minHeight: groupRowHeight),
        decoration: BoxDecoration(border: RowLines(t.hairline)),
        child: Row(
          children: [
            const SizedBox(width: FlatSection.margin),
            Expanded(
              child: Text(
                g.name,
                style: TextStyle(
                  fontSize: t.size.body,
                  fontWeight: t.weight.bold,
                  color: t.text,
                ),
              ),
            ),
            ReorderableDragStartListener(
              index: index,
              child: SizedBox(
                width: 48,
                height: groupRowHeight - 1,
                child: Icon(AppIcons.drag, color: t.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Where a group can be dropped, while there are none there.
  Widget _dropHere() {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        0,
        FlatSection.margin,
        12,
      ),
      child: Text(
        copy.muscleGroups.dropHere,
        style: TextStyle(fontSize: t.size.body, color: t.muted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    context.watch<WorkoutProvider>();
    final c = copy.muscleGroups;
    final shown =
        _changed ??
        (
          home: Muscles.groups.where((g) => g.onHome).toList(),
          others: Muscles.groups.where((g) => !g.onHome).toList(),
        );
    final line = shown.home.length;
    return ReorderableListView.builder(
      scrollController: _scroll,
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.only(bottom: 24),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [PartHeading(c.tracked), if (shown.home.isEmpty) _dropHere()],
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FlatRow(
            icon: AppIcons.add,
            label: c.add,
            chevron: false,
            onTap: _busy ? null : _add,
          ),
          if (_own)
            FlatRow(
              icon: AppIcons.refresh,
              label: c.reset,
              chevron: false,
              onTap: _busy ? null : _reset,
            ),
        ],
      ),
      // Those tracked, the line between, then the rest.
      itemCount: line + 1 + shown.others.length,
      onReorderItem: (from, to) => _reorder(shown, from, to),
      itemBuilder: (context, i) => i == line
          ? Column(
              key: const ValueKey('line'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PartHeading(c.notTracked),
                if (shown.others.isEmpty) _dropHere(),
              ],
            )
          : _row(i < line ? shown.home[i] : shown.others[i - line - 1], i),
    );
  }
}

/// What a part of the list is, in small words over it.
class PartHeading extends StatelessWidget {
  final String text;

  const PartHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        14,
        FlatSection.margin,
        6,
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: t.size.small,
          fontWeight: t.weight.bold,
          color: t.muted,
        ),
      ),
    );
  }
}

/// The edit that puts [id] where the two lists show it. They are one list in
/// the account, so it goes by its neighbour in its own part of the page: in
/// front of the one after it there, else behind the one before it.
@visibleForTesting
Map<String, Object?> moveOf(
  String id,
  List<MuscleGroup> home,
  List<MuscleGroup> others,
) {
  final part = home.any((g) => g.id == id) ? home : others;
  final at = part.indexWhere((g) => g.id == id);
  String? before;
  if (at + 1 < part.length) {
    before = part[at + 1].id;
  } else if (at > 0) {
    final rest = [
      for (final g in Muscles.groups)
        if (g.id != id) g.id,
    ];
    final behind = rest.indexOf(part[at - 1].id);
    before = behind + 1 < rest.length ? rest[behind + 1] : null;
  }
  return {
    'move': 'muscle_groups[$id]',
    'before': before == null ? null : 'muscle_groups[$before]',
  };
}
