/// One of the person's muscle groups made or changed. A group is only a way
/// to look at the muscles: nothing here changes an exercise, the programme or
/// anything recorded.
library;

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
import '../../widgets/common/flat.dart';
import '../../widgets/common/number_line.dart';
import '../../widgets/dialogs/confirm_dialog.dart';
import '../../widgets/muscle_ticks.dart';
import '../../widgets/program_lines.dart';
import '../program/rule_fields.dart' show SaveBar, Unsaved;

/// [group]'s editor, or a new one's when null.
/// The group's id once it is saved; null when it wasn't, or was removed.
Future<String?> editMuscleGroup(BuildContext context, MuscleGroup? group) =>
    pushPage<String>(
      context,
      name: 'page/muscle-group-editor',
      page: (_) => MuscleGroupEditor(group: group),
    );

/// [edits] to the groups made; false, and why said, when they weren't.
Future<bool> sendGroups(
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

/// A group: its name, the muscles in it, whether it is tracked and what it
/// aims for.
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
    final made = await sendGroups(context, edits);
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
      Semantics(
        checked: _onHome,
        child: FlatRow(
          key: const Key('group-track'),
          label: c.track,
          subtitle: c.trackDetail,
          chevron: false,
          trailing: Icon(
            _onHome ? AppIcons.boxTicked : AppIcons.box,
            size: t.size.titleLg,
            color: _onHome ? t.primary : t.muted,
          ),
          onTap: () => setState(() => _onHome = !_onHome),
        ),
      ),
      // Not tracked, nothing aims for it.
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
