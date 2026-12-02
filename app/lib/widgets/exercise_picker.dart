import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../gen/copy.dart';
import '../screens/program/exercise_edit_screen.dart';
import '../gen/workout/v1/workout.pb.dart' show ExercisePlan;
import '../gen/workout/v1/workout.pbenum.dart';
import '../logic/exercises.dart';
import '../theme/app_theme.dart';
import '../theme/theme_spec.dart';
import 'dialogs/confirm_dialog.dart';
import 'exercise_graphic.dart';
import '../theme/app_icons.dart';

/// Per-body-part accent colour, used for both the filter chips and the row tags.
Color bodyPartColor(BuildContext context, BodyPart part) =>
    context.tokens.bodyParts[part.index];

/// Opens the full-height exercise picker as a staged selection: the user
/// picks freely, nothing applies until SAVE (the big button at the
/// bottom), and dismissing it (swipe, tap outside, back) with changes asks
/// first. Presented on the root navigator so it covers the workout
/// bottom bar. [onSave] receives the final selection.
Future<void> showExercisePicker({
  required BuildContext context,
  required Set<String> initialSelected,
  required void Function(Set<String> selected) onSave,
  List<ExercisePlan> plans = const [],
  Set<String> excluded = const {},
}) {
  return showModalBottomSheet(
    context: context,
    routeSettings: const RouteSettings(name: 'sheet/exercise-picker'),
    isScrollControlled: true,
    useRootNavigator: true,
    // The sheet's own drag would pop without asking, so it is off: dragging
    // the list, handle or header down to the sheet's smallest size closes it
    // instead, through _close, which asks first when there are changes.
    isDismissible: true,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _ExercisePickerSheet(
      initialSelected: initialSelected,
      onSave: onSave,
      plans: plans,
      excluded: excluded,
    ),
  );
}

class _ExercisePickerSheet extends StatefulWidget {
  final Set<String> initialSelected;
  final void Function(Set<String> selected) onSave;
  final List<ExercisePlan> plans;

  /// Not offered at all: in a workout, the exercises already in it (one
  /// exercise appears once).
  final Set<String> excluded;

  const _ExercisePickerSheet({
    required this.initialSelected,
    required this.onSave,
    required this.plans,
    required this.excluded,
  });

  @override
  State<_ExercisePickerSheet> createState() => _ExercisePickerSheetState();
}

class _ExercisePickerSheetState extends State<_ExercisePickerSheet> {
  static const _machinesPrefKey = 'picker_show_machines';

  final TextEditingController _searchController = TextEditingController();
  final Set<String> _selected = {};
  String _query = '';
  BodyPart? _filter; // null = All
  // Default to rack-and-dumbbell exercises: at the squat rack you should
  // not have to scroll past machines you would have to go hunting for.
  // The toggle persists.
  bool _showMachines = false;
  Map<String, EquipmentKind>? _equipment;

  @override
  void initState() {
    super.initState();
    if (widget.plans.isNotEmpty) {
      _equipment = {
        for (final plan in widget.plans) plan.decision.exercise: plan.equipment,
      };
    }
    unawaited(_loadMachinesPref());
    _selected.addAll(widget.initialSelected);
    _searchController.addListener(() {
      if (_query != _searchController.text) {
        setState(() => _query = _searchController.text);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _sheet.dispose();
    super.dispose();
  }

  Future<void> _loadMachinesPref() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _showMachines = prefs.getBool(_machinesPrefKey) ?? false);
  }

  Future<void> _setShowMachines(bool value) async {
    setState(() => _showMachines = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_machinesPrefKey, value);
  }

  bool _isMachineOrCable(String exercise) {
    final kind = _equipment?[exercise];
    return kind == EquipmentKind.EQUIPMENT_KIND_MACHINE ||
        kind == EquipmentKind.EQUIPMENT_KIND_CABLE;
  }

  List<CatalogExercise> get _filtered {
    final q = _query.trim().toLowerCase();
    return exerciseCatalog.where((info) {
      if (widget.excluded.contains(info.key)) return false;
      if (_filter != null && !info.bodyParts.contains(_filter)) return false;
      // Searching overrides the equipment filter — a typed name always wins.
      if (_equipment != null &&
          !_showMachines &&
          q.isEmpty &&
          _isMachineOrCable(info.key) &&
          !_selected.contains(info.key)) {
        return false;
      }
      if (q.isEmpty) return true;
      return info.name.toLowerCase().contains(q);
    }).toList();
  }

  void _toggle(String exercise) {
    setState(() {
      if (!_selected.remove(exercise)) {
        _selected.add(exercise);
      }
    });
  }

  bool get _dirty =>
      _selected.length != widget.initialSelected.length ||
      !_selected.containsAll(widget.initialSelected);

  void _save() {
    widget.onSave(Set.of(_selected));
    Navigator.pop(context);
  }

  Future<void> _close() async {
    if (!_dirty) {
      Navigator.pop(context);
      return;
    }
    final discard = await confirmDialog(
      context,
      title: copy.exercisePicker.discardTitle,
      body: copy.exercisePicker.discardBody,
      confirm: copy.exercisePicker.discardConfirm,
      cancel: copy.exercisePicker.discardCancel,
    );
    if (discard && mounted) Navigator.pop(context);
  }

  final _sheet = DraggableScrollableController();

  /// The handle and header move the sheet as the list does, so a drag on
  /// them down to the smallest size closes it through [_onExtent] too.
  void _dragSheet(BuildContext context, DragUpdateDetails details) {
    final height = MediaQuery.sizeOf(context).height;
    _sheet.jumpTo(
      (_sheet.size - details.primaryDelta! / height).clamp(0.5, 0.95),
    );
  }

  /// Whether the sheet is held at its smallest size, so a drag that keeps
  /// it there asks once rather than on every frame.
  bool _atMinExtent = false;

  bool _onExtent(DraggableScrollableNotification n) {
    final atMin = n.extent <= n.minExtent + 0.001;
    if (atMin && !_atMinExtent) unawaited(_close());
    _atMinExtent = atMin;
    return false;
  }

  /// A lift of the person's own, made in the editor and picked.
  Future<void> _newExercise() async {
    final key = await editExercise(context);
    if (key == null || !mounted) return;
    setState(() => _selected.add(key));
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final filtered = _filtered;

    // Leaving with changes asks first, however it's left.
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: NotificationListener<DraggableScrollableNotification>(
        onNotification: _onExtent,
        child: DraggableScrollableSheet(
          controller: _sheet,
          initialChildSize: 0.9,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          shouldCloseOnMinExtent: false,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(color: AppTheme.sheetColor(context)),
              child: Column(
                children: [
                  // grab handle and header: dragging them moves the sheet
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragUpdate: (d) => _dragSheet(context, d),
                    child: Column(
                      children: [
                        AppTheme.sheetHandle(context),
                        // header
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  copy.exercisePicker.title,
                                  style: TextStyle(
                                    fontSize: context.tokens.size.subtitle,
                                    fontWeight: context.tokens.weight.heavy,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _newExercise,
                                icon: const Icon(AppIcons.add),
                                label: Text(copy.exerciseEditor.newButton),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // search: on the same 20 inset as the filters and the list
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: copy.exercisePicker.searchHint,
                        prefixIcon: const Icon(AppIcons.search, size: 20),
                        isDense: true,
                        filled: true,
                        fillColor: colorScheme.surfaceContainerHighest
                            .withValues(alpha: 0.3),
                        border: OutlineInputBorder(
                          borderRadius: context.tokens.brSm,
                          borderSide: BorderSide(color: colorScheme.outline),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                    ),
                  ),
                  // body-part filters
                  SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      children: [
                        _FilterChip(
                          label: copy.exercisePicker.all,
                          color: colorScheme.primary,
                          selected: _filter == null,
                          onTap: () => setState(() => _filter = null),
                        ),
                        for (final part in BodyPart.values)
                          _FilterChip(
                            label: bodyPartLabels[part]!,
                            color: bodyPartColor(context, part),
                            selected: _filter == part,
                            // In its colour, like the tags on the rows below.
                            alwaysOutlined: true,
                            onTap: () => setState(
                              () => _filter = _filter == part ? null : part,
                            ),
                          ),
                        if (_equipment != null)
                          _FilterChip(
                            label: _showMachines
                                ? copy.exercisePicker.hideMachines
                                : copy.exercisePicker.showMachines,
                            color: colorScheme.tertiary,
                            selected: _showMachines,
                            onTap: () => _setShowMachines(!_showMachines),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  // list
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              copy.exercisePicker.empty,
                              style: TextStyle(color: colorScheme.outline),
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) => Divider(
                              height: 1,
                              color: colorScheme.outline.withValues(
                                alpha: 0.15,
                              ),
                            ),
                            itemBuilder: (context, i) {
                              final info = filtered[i];
                              return _ExerciseRow(
                                info: info,
                                selected: _selected.contains(info.key),
                                onTap: () => _toggle(info.key),
                              );
                            },
                          ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                      child: SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton(
                          onPressed: _dirty ? _save : null,
                          child: Text(
                            copy.exercisePicker.save,
                            style: TextStyle(
                              fontSize: context.tokens.size.bodyLg,
                              fontWeight: context.tokens.weight.heavy,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final bool alwaysOutlined;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
    this.alwaysOutlined = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: selected
                ? color
                : colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
            borderRadius: context.tokens.brLg,
            border: Border.all(
              color: alwaysOutlined && !selected
                  ? color
                  : colorScheme.outline.withValues(alpha: 0.4),
              width: alwaysOutlined && !selected ? 2 : 1.5,
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: context.tokens.size.body,
              fontWeight: context.tokens.weight.heavy,
              color: selected
                  ? colorScheme.surface
                  : (alwaysOutlined ? color : colorScheme.onSurface),
            ),
          ),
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
    final colorScheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: context.tokens.brMd,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            // thumbnail tile
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.25,
                ),
                borderRadius: context.tokens.brMd,
              ),
              alignment: Alignment.center,
              child: ExerciseGraphic(exercise: info.key, size: 60),
            ),
            const SizedBox(width: 14),
            // name + tags
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    info.name,
                    style: TextStyle(
                      fontSize: context.tokens.size.bodyLg,
                      fontWeight: context.tokens.weight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final part in info.bodyParts) _Tag(part: part),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // add / added toggle
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected
                    ? colorScheme.primary
                    : colorScheme.surfaceContainerHighest.withValues(
                        alpha: 0.3,
                      ),
                border: Border.all(
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.outline.withValues(alpha: 0.5),
                  width: 1.5,
                ),
              ),
              child: Icon(
                selected ? AppIcons.check : AppIcons.add,
                size: 20,
                color: selected ? colorScheme.surface : colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final BodyPart part;

  const _Tag({required this.part});

  @override
  Widget build(BuildContext context) {
    final color = bodyPartColor(context, part);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: context.tokens.brXs,
      ),
      child: Text(
        bodyPartLabels[part]!,
        style: TextStyle(
          fontSize: context.tokens.size.small,
          fontWeight: context.tokens.weight.heavy,
          color: color,
        ),
      ),
    );
  }
}
