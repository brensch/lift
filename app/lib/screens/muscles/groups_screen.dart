/// The person's muscle groups: which are on Home, in what order, and one of
/// them made or changed. A group is only a way to look at the muscles:
/// nothing here changes an exercise, the programme or anything recorded.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/muscles.dart';
import '../../logic/program_doc.dart' show keyFor;
import '../../logic/say_error.dart';
import '../../providers/workout_provider.dart';
import '../../theme/app_icons.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/choice.dart';
import '../../widgets/common/flat.dart';
import '../../widgets/common/number_line.dart';
import '../../widgets/connect_ai.dart';
import '../../widgets/dialogs/confirm_dialog.dart';
import '../../widgets/muscle_ticks.dart';
import '../../widgets/program_lines.dart';
import '../program/rule_fields.dart' show SaveBar, Unsaved;

Future<void> openMuscleGroups(BuildContext context) => pushPage<void>(
  context,
  name: 'page/muscle-groups',
  page: (_) => const MuscleGroupsScreen(),
);

/// [group]'s editor, or a new one's when null.
/// The group's id once it is saved; null when it wasn't, or was removed.
Future<String?> editMuscleGroup(BuildContext context, MuscleGroup? group) =>
    pushPage<String>(
      context,
      name: 'page/muscle-group-editor',
      page: (_) => MuscleGroupEditor(group: group),
    );

/// [edits] to the groups made; false, and why said, when they weren't.
Future<bool> _send(
  BuildContext context,
  List<Map<String, Object?>> edits,
) async {
  final c = copy.muscleGroups;
  final messenger = ScaffoldMessenger.of(context);
  void tell(String text) => messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  try {
    final wrong = await context.read<WorkoutProvider>().editProgram(edits);
    if (wrong.isEmpty) return true;
    tell(switch (wrong.first.code) {
      'name_taken' => c.nameTaken,
      'name' => copy.muscles.nameNeeded,
      'group_empty' => c.membersNeeded,
      _ => c.failed,
    });
  } catch (e) {
    tell(sayError(e));
  }
  return false;
}

/// The groups as the page shows them: those on Home, then the rest.
typedef _Split = ({List<MuscleGroup> home, List<MuscleGroup> others});

class MuscleGroupsScreen extends StatefulWidget {
  const MuscleGroupsScreen({super.key});

  @override
  State<MuscleGroupsScreen> createState() => _MuscleGroupsScreenState();
}

class _MuscleGroupsScreenState extends State<MuscleGroupsScreen> {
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
          duration: MediaQuery.disableAnimationsOf(context)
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
    await _send(context, edits);
    if (mounted) {
      setState(() {
        _busy = false;
        _changed = null;
      });
    }
  }

  /// A row dragged elsewhere: over the line between the two it's on Home,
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

  static String _sub(MuscleGroup g) {
    final c = copy.muscleGroups;
    final n = g.muscles.length;
    final said = g.onHome
        ? (n == 1 ? c.groupSubOne : c.groupSub)
        : (n == 1 ? c.offSubOne : c.offSub);
    return said
        .replaceAll('{sets}', weekText(g.targetLow, g.targetHigh))
        .replaceAll('{n}', '$n');
  }

  Widget _row(MuscleGroup g, int index) => AnimatedContainer(
    key: ValueKey(g.id),
    duration: const Duration(milliseconds: 300),
    color: g.id == _lit
        ? context.tokens.primary.withValues(alpha: 0.16)
        : context.tokens.primary.withValues(alpha: 0),
    child: _groupRow(g, index),
  );

  Widget _groupRow(MuscleGroup g, int index) => FlatRow(
    key: g.id == _lit ? _litRow : null,
    leading: ReorderableDragStartListener(
      index: index,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 10, 12, 10),
        child: Icon(AppIcons.drag, color: context.tokens.muted),
      ),
    ),
    label: g.name,
    subtitle: _sub(g),
    onTap: () => editMuscleGroup(context, g),
  );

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
    final t = context.tokens;
    final c = copy.muscleGroups;
    final shown =
        _changed ??
        (
          home: Muscles.groups.where((g) => g.onHome).toList(),
          others: Muscles.groups.where((g) => !g.onHome).toList(),
        );
    final line = shown.home.length;
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title), actions: const [AiButton()]),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ReorderableListView.builder(
              scrollController: _scroll,
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      FlatSection.margin,
                      14,
                      FlatSection.margin,
                      0,
                    ),
                    child: Text(
                      c.hint,
                      style: TextStyle(fontSize: t.size.body, color: t.text),
                    ),
                  ),
                  FlatHeading(c.aimed),
                  if (shown.home.isEmpty) _dropHere(),
                ],
              ),
              footer: _own
                  ? FlatRow(
                      icon: AppIcons.refresh,
                      label: c.reset,
                      chevron: false,
                      onTap: _busy ? null : _reset,
                    )
                  : null,
              // Those on Home, the line between, then the rest.
              itemCount: line + 1 + shown.others.length,
              onReorderItem: (from, to) => _reorder(shown, from, to),
              itemBuilder: (context, i) => i == line
                  ? Column(
                      key: const ValueKey('line'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FlatHeading(c.notAimed),
                        if (shown.others.isEmpty) _dropHere(),
                      ],
                    )
                  : _row(
                      i < line ? shown.home[i] : shown.others[i - line - 1],
                      i,
                    ),
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                FlatSection.margin,
                8,
                FlatSection.margin,
                0,
              ),
              child: FilledButton(onPressed: _add, child: Text(c.add)),
            ),
          ),
        ],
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

/// A group: its name, the muscles in it, whether it is on Home and what it
/// aims for there.
class MuscleGroupEditor extends StatefulWidget {
  /// The group as it is; null for a new one.
  final MuscleGroup? group;

  const MuscleGroupEditor({super.key, this.group});

  @override
  State<MuscleGroupEditor> createState() => _MuscleGroupEditorState();
}

class _MuscleGroupEditorState extends State<MuscleGroupEditor>
    with Unsaved<MuscleGroupEditor> {
  late final MuscleGroup? _was = widget.group;

  /// A standard one as the app has it.
  late final MuscleGroup? _apps = Muscles.standard
      .where((g) => g.id == _was?.id)
      .firstOrNull;

  late String _name = _was?.name ?? '';

  /// '' while it is only the name, cut: it goes where the name goes.
  late String _short = _was == null || _was.shortName == _cut(_was.name)
      ? ''
      : _was.shortName;
  late final Amounts _members = _amounts(_was);
  late bool _onHome = _was?.onHome ?? true;

  /// Its own sets a week; null: the programme's.
  late (int, int)? _target = _targetWas;
  late final (int, int)? _targetWas = _was != null && _was.ownTarget
      ? (_was.targetLow, _was.targetHigh)
      : null;

  /// The most as it was when the fewest began to be typed: a figure on the
  /// way to another moves the most only for as long as it stands.
  int? _mostWas;

  bool _busy = false;

  static Amounts _amounts(MuscleGroup? g) =>
      Amounts({for (final m in g?.muscles ?? const <String>[]) m: 1});

  @override
  Object? get editing => [
    _name.trim(),
    _short.trim(),
    _members.of.keys.toList()..sort(),
    _onHome,
    '$_target',
  ];

  @override
  void initState() {
    super.initState();
    edited;
  }

  /// What it aims for without a target of its own: the programme's, which a
  /// standard group has unless it was given one.
  (int, int) get _usual {
    final g = [
      ...Muscles.standard,
      ...Muscles.groups,
    ].where((g) => !g.ownTarget).firstOrNull;
    return g == null ? (10, 20) : (g.targetLow, g.targetHigh);
  }

  String get _shortName {
    final own = _short.trim();
    return _cut(own.isEmpty ? _name.trim() : own);
  }

  static String _cut(String name) => name.characters.take(12).toString().trim();

  /// Whether it is, or would be once saved, as the app has it: but for where
  /// it is shown.
  bool get _asApps {
    final apps = _apps!;
    return _name.trim() == apps.name &&
        _shortName == apps.shortName &&
        _members.sameAs(_amounts(apps)) &&
        _target == null;
  }

  void _backToApps() => setState(() {
    final apps = _apps!;
    _name = apps.name;
    _short = apps.shortName == _cut(apps.name) ? '' : apps.shortName;
    _members.of
      ..clear()
      ..addAll(_amounts(apps).of);
    _target = null;
  });

  /// In the core's order, whatever order they were ticked in.
  List<String> get _muscles => [
    for (final m in Muscles.all)
      if (_members[m.id] > 0) m.id,
  ];

  List<Map<String, Object?>> _edits() {
    final target = _target == null
        ? null
        : {'low': _target!.$1, 'high': _target!.$2};
    final was = _was;
    if (was == null) {
      final id = 'my_${keyFor(_name.trim(), (_) => false)}';
      final short = id.substring(0, id.length.clamp(0, 44));
      var own = short;
      for (var n = 2; Muscles.group(own) != null; n++) {
        own = '${short}_$n';
      }
      return [
        {
          'set': 'muscle_groups[$own]',
          'value': {
            'name': _name.trim(),
            'short_name': _shortName,
            'muscles': _muscles,
            'on_home': _onHome,
            'target': ?target,
          },
        },
      ];
    }
    final at = 'muscle_groups[${was.id}]';
    return [
      if (_name.trim() != was.name) {'set': '$at.name', 'value': _name.trim()},
      if (_shortName != was.shortName)
        {'set': '$at.short_name', 'value': _shortName},
      if (!_members.sameAs(_amounts(was)))
        if (_apps != null && _members.sameAs(_amounts(_apps)))
          {'unset': '$at.muscles'}
        else
          {'set': '$at.muscles', 'value': _muscles},
      if (_onHome != was.onHome) {'set': '$at.on_home', 'value': _onHome},
      // Only when it was changed here: another phone may have meanwhile.
      if (_target != _targetWas)
        if (target != null)
          {'set': '$at.target', 'value': target}
        else
          {'unset': '$at.target'},
    ];
  }

  /// What it still lacks; null once it can be saved.
  String? get _needs {
    final named = _name.trim().isNotEmpty;
    if (_members.isEmpty) {
      return named
          ? copy.muscleGroups.membersNeeded
          : copy.exerciseEditor.bothNeeded;
    }
    return named ? null : copy.muscles.nameNeeded;
  }

  Future<void> _save() async {
    // What is in a box still being typed in counts, and its keyboard doesn't
    // come back with the page underneath.
    FocusManager.instance
      ..primaryFocus?.unfocus()
      ..applyFocusChangesIfNeeded();
    final before = {for (final g in Muscles.groups) g.id};
    await _sendAndClose(
      _edits(),
      () =>
          _was?.id ??
          Muscles.groups.where((g) => !before.contains(g.id)).firstOrNull?.id,
    );
  }

  Future<void> _sendAndClose(
    List<Map<String, Object?>> edits, [
    String? Function()? saved,
  ]) async {
    setState(() => _busy = true);
    final made = await _send(context, edits);
    if (!mounted) return;
    setState(() => _busy = false);
    if (made) Navigator.pop(context, saved?.call());
  }

  Future<void> _remove() async {
    final c = copy.muscleGroups;
    final sure = await confirmDialog(
      context,
      title: c.removeTitle.replaceAll('{name}', _was!.name),
      body: c.removeBody,
      confirm: c.removeConfirm,
      cancel: c.cancel,
      destructive: true,
    );
    if (sure && mounted) {
      await _sendAndClose([
        {'remove': 'muscle_groups[${_was.id}]'},
      ]);
    }
  }

  @override
  Widget build(BuildContext context) => guardUnsaved(_page(context));

  Widget _page(BuildContext context) => Scaffold(
    appBar: AppBar(title: PageTitle(_was?.name ?? copy.muscleGroups.newTitle)),
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: _lines()),
        ),
        SaveBar(onSave: _save, busy: _busy, edited: edited, needs: _needs),
      ],
    ),
  );

  static const _label = 110.0;

  Widget _words(
    String label,
    String value,
    int most,
    ValueChanged<String> onTyped, {
    String unset = '',
    String? prompt,
  }) {
    final text = value.trim();
    return ProgramLine(
      label: label,
      labelWidth: _label,
      value: text.isNotEmpty
          ? text
          : unset.isNotEmpty
          ? unset
          : prompt ?? copy.exerciseEditor.optional,
      quiet: text.isEmpty,
      onTap: () async {
        final typed = await askText(
          context,
          title: label,
          initial: value,
          maxLength: most,
        );
        if (mounted) setState(() => onTyped(typed));
      },
    );
  }

  /// What is in it, by the app's own groups where it has all of one.
  String get _membersLine => namesOf(
    _muscles,
    Muscles.standard.where((g) => g.id != _was?.id),
  ).join(', ');

  List<Widget> _lines() {
    final t = context.tokens;
    final c = copy.muscleGroups;
    final m = copy.muscles;
    final (low, high) = _target ?? _usual;
    final own = _target != null;
    // Both on one scale, so more is further along; few go past 40.
    final scale = (0, high > 40 ? 100 : 40);
    final members = _membersLine;
    return [
      _words(m.name, _name, 40, prompt: m.nameNeeded, (v) => _name = v),
      _words(m.shortName, _short, 12, (v) => _short = v, unset: _shortName),
      ProgramLine(
        label: c.members,
        labelWidth: _label,
        value: members.isEmpty ? copy.exerciseEditor.musclesPrompt : members,
        wraps: true,
        quiet: members.isEmpty,
        onTap: () {
          ScaffoldMessenger.of(context).hideCurrentSnackBar();
          tickMembers(
            context,
            amounts: _members,
            onChanged: () => setState(() {}),
          );
        },
      ),
      ChoiceLine<bool>(
        label: c.aim,
        labelWidth: _label,
        selected: _onHome,
        options: [(true, copy.rules.on, ''), (false, copy.rules.off, '')],
        detail: _onHome ? c.aimDetail : null,
        wraps: true,
        onPicked: (on) => setState(() => _onHome = on),
      ),
      // Off Home nothing aims for it.
      if (_onHome) ...[
        Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (typing) => _mostWas = typing ? high : null,
          child: NumberLine(
            label: c.targetLow,
            value: low,
            min: 0,
            max: 100,
            scale: scale,
            live: true,
            detail: own ? null : m.programmeDefault,
            quiet: !own,
            // Past the most, the most goes with it.
            onChanged: (v) => setState(
              () =>
                  _target = (v.toInt(), math.max(v.toInt(), _mostWas ?? high)),
            ),
          ),
        ),
        NumberLine(
          label: c.targetHigh,
          value: high,
          min: low,
          max: 100,
          scale: scale,
          live: true,
          detail: own ? null : m.programmeDefault,
          note: c.targetMostNote,
          quiet: !own,
          onChanged: (v) => setState(() => _target = (low, v.toInt())),
        ),
        Padding(
          padding: const EdgeInsets.all(FlatSection.margin),
          child: Text(
            c.targetNote,
            style: TextStyle(fontSize: t.size.small, color: t.muted),
          ),
        ),
      ],
      // One of the app's has all of it put back at once; their own has only
      // its target to give back.
      if (_apps != null && !_asApps)
        FlatRow(
          key: const Key('group-back'),
          icon: AppIcons.refresh,
          label: c.standard.replaceAll('{name}', _apps.name),
          chevron: false,
          onTap: _busy ? null : _backToApps,
        )
      else if (_apps == null && _onHome && own)
        FlatRow(
          icon: AppIcons.refresh,
          label: c.usual.replaceAll('{sets}', weekText(_usual.$1, _usual.$2)),
          chevron: false,
          onTap: _busy ? null : () => setState(() => _target = null),
        ),
      if (_was != null && !_was.standard)
        FlatRow(
          icon: AppIcons.delete,
          label: c.remove,
          chevron: false,
          onTap: _busy ? null : _remove,
        ),
    ];
  }
}
