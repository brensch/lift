import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../screens/program/exercise_edit_screen.dart';
import '../logic/exercises.dart';
import '../theme/theme_spec.dart';
import 'dialogs/confirm_dialog.dart';
import 'common/flat.dart';
import 'lift_guide.dart';
import '../theme/app_icons.dart';

/// Add exercises, a page: the one way to add lifts, to a workout being
/// edited and to one under way. Search and the body parts narrow the list;
/// tap to pick as many as wanted; nothing is added until the button at the
/// bottom, which says how many. Going back with some picked asks first. On
/// the root navigator, over the menu and any join request's banner.
///
/// [already] are the lifts in the workout: not offered (a lift is in a
/// workout once). [onAdd] gets the picks, in the order they were tapped.
Future<void> showExercisePicker({
  required BuildContext context,
  required Set<String> already,
  required void Function(List<String> picked) onAdd,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(
    settings: const RouteSettings(name: 'page/add-exercises'),
    builder: (_) => _AddExercisesPage(already: already, onAdd: onAdd),
  ),
);

class _AddExercisesPage extends StatefulWidget {
  final Set<String> already;
  final void Function(List<String> picked) onAdd;

  const _AddExercisesPage({required this.already, required this.onAdd});

  @override
  State<_AddExercisesPage> createState() => _AddExercisesPageState();
}

class _AddExercisesPageState extends State<_AddExercisesPage> {
  final _search = TextEditingController();

  /// In the order tapped.
  final _picked = <String>{};
  BodyPart? _filter; // null = All

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  /// What the search and the body part leave, A to Z.
  List<CatalogExercise> get _filtered {
    final q = _search.text.trim().toLowerCase();
    return exerciseCatalog
        .where(
          (info) =>
              !widget.already.contains(info.key) &&
              (_filter == null || info.bodyParts.contains(_filter)) &&
              (q.isEmpty || info.name.toLowerCase().contains(q)),
        )
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  void _toggle(String exercise) => setState(() {
    if (!_picked.remove(exercise)) _picked.add(exercise);
  });

  void _add() {
    widget.onAdd(List.of(_picked));
    Navigator.pop(context);
  }

  /// Back with lifts picked: asks first.
  Future<void> _askToLeave() async {
    final c = copy.exercisePicker;
    final discard = await confirmDialog(
      context,
      title: c.discardTitle,
      body: c.discardBody,
      confirm: c.discardConfirm,
      cancel: c.discardCancel,
    );
    if (discard && mounted) Navigator.pop(context);
  }

  /// A lift of the person's own, made in the editor and picked.
  Future<void> _newExercise() async {
    final key = await editExercise(context);
    if (key == null || !mounted) return;
    setState(() => _picked.add(key));
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.exercisePicker;
    final filtered = _filtered;
    return PopScope(
      canPop: _picked.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_askToLeave());
      },
      child: Scaffold(
        appBar: AppBar(title: PageTitle(c.title)),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(border: RowLines(t.hairline)),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: c.searchHint,
                  prefixIcon: const Icon(AppIcons.search, size: 20),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(AppIcons.close, size: 18),
                          onPressed: () => setState(_search.clear),
                        ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            FlatScrollTabs(
              labels: [
                c.all,
                for (final part in BodyPart.values) bodyPartLabels[part]!,
              ],
              colors: [
                for (var i = 0; i <= BodyPart.values.length; i++) t.text,
              ],
              selected: _filter == null ? 0 : _filter!.index + 1,
              onSelect: (i) => setState(
                () => _filter = i == null || i == 0
                    ? null
                    : BodyPart.values[i - 1],
              ),
              toggles: true,
            ),
            // A row to make a new lift first, then the lifts A to Z.
            Expanded(
              child: ListView.builder(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: 1 + max(filtered.length, 1),
                itemBuilder: (context, i) {
                  if (i == 0) {
                    return FlatRow(
                      key: const Key('picker-new-exercise'),
                      icon: AppIcons.add,
                      label: copy.exerciseEditor.newButton,
                      onTap: _newExercise,
                    );
                  }
                  if (filtered.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(32),
                      child: Center(
                        child: Text(c.empty, style: TextStyle(color: t.muted)),
                      ),
                    );
                  }
                  final info = filtered[i - 1];
                  return _ExerciseRow(
                    info: info,
                    selected: _picked.contains(info.key),
                    onTap: () => _toggle(info.key),
                  );
                },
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
                child: FilledButton(
                  onPressed: _picked.isEmpty ? null : _add,
                  child: Text(switch (_picked.length) {
                    0 => c.title,
                    1 => c.addOne,
                    final n => c.addMany.replaceAll('{n}', '$n'),
                  }),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  final CatalogExercise info;
  final bool selected;
  final VoidCallback onTap;

  const _ExerciseRow({
    required this.info,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: FlatSection.margin,
            vertical: 8,
          ),
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          // Every row as tall as one with a guide.
          constraints: const BoxConstraints(minHeight: 56 + 16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      info.name,
                      style: TextStyle(
                        fontSize: t.size.bodyLg,
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final part in info.bodyParts) _Tag(part: part),
                      ],
                    ),
                  ],
                ),
              ),
              // The guide by the plus, for a lift that has one: the name
              // starts at the edge either way.
              if (hasLiftGuide(info.key)) ...[
                const SizedBox(width: 12),
                LiftGuide(exercise: info.key, size: 56),
              ],
              const SizedBox(width: 12),
              Icon(
                selected ? AppIcons.check : AppIcons.add,
                size: t.size.title,
                color: selected ? t.primary : t.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A body part it trains: a plain pill, one colour for all.
class _Tag extends StatelessWidget {
  final BodyPart part;

  const _Tag({required this.part});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: t.brSm,
        border: Border.all(color: t.hairline),
      ),
      child: Text(
        bodyPartLabels[part]!,
        style: TextStyle(
          fontSize: t.size.caption,
          fontWeight: t.weight.bold,
          color: t.muted,
        ),
      ),
    );
  }
}
