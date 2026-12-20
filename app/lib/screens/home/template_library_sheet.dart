/// Your workouts, opened by the pencils on Home's workouts: one list of
/// them all, each with its drag handle, name and lifts, a switch for
/// whether it's a favourite, and delete. Home suggests the next workout
/// from the favourites; the others wait behind its More. Tapping a workout
/// opens it in the editor. Add workout, at the bottom, offers a new one,
/// the library's and the ready-made plans ([AddWorkoutPage]).
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../gen/copy.dart';
import '../../logic/say_error.dart';
import '../../gen/workout/v1/workout.pb.dart';
import '../../logic/rotation_text.dart';
import '../../providers/workout_provider.dart';
import '../../theme/theme_spec.dart';
import '../../widgets/common/flat.dart';
import 'template_editor.dart';
import '../../widgets/template_row.dart';
import '../../theme/app_icons.dart';

Future<void> showTemplateLibrary(
  BuildContext context, {
  required WorkoutProvider provider,
}) {
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: 'page/template-library'),
      builder: (_) => ChangeNotifierProvider.value(
        value: provider,
        child: const TemplateLibraryPage(),
      ),
    ),
  );
}

class TemplateLibraryPage extends StatefulWidget {
  const TemplateLibraryPage({super.key});

  @override
  State<TemplateLibraryPage> createState() => _LibrarySheetState();
}

class _LibrarySheetState extends State<TemplateLibraryPage> {
  final Set<String> _busy = {};

  /// A drag's or a switch's result, shown until the core's answer
  /// replaces it.
  List<WorkoutTemplate>? _changed;

  @override
  void initState() {
    super.initState();
    // Fetched while this page is up, so Add workout opens with it.
    context.read<WorkoutProvider>().service.templateLibrary().ignore();
  }

  /// Run [action] for [id], one at a time, saying so if it fails.
  Future<void> _run(String id, Future<void> Function() action) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(sayError(e))));
      }
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  void _edit(WorkoutTemplate template) {
    final wp = context.read<WorkoutProvider>();
    showTemplateEditor(context, template: template, provider: wp);
  }

  /// Show [next] at once, and have [save] make it so.
  Future<void> _change(
    String id,
    List<WorkoutTemplate> next,
    Future<void> Function() save,
  ) async {
    if (_busy.contains(id)) return;
    setState(() => _changed = next);
    await _run(id, save);
    if (mounted) setState(() => _changed = null);
  }

  /// A workout dragged elsewhere in the list; which are favourites stays.
  Future<void> _reorder(List<WorkoutTemplate> shown, int from, int to) {
    final next = List.of(shown);
    next.insert(to, next.removeAt(from));
    final wp = context.read<WorkoutProvider>();
    return _change(
      '__order__',
      next,
      () => wp.reorderTemplates([for (final t in next) t.id]),
    );
  }

  /// A favourite or not: it stays where it is in the list.
  Future<void> _setFavourite(
    List<WorkoutTemplate> shown,
    WorkoutTemplate template,
    bool favourite,
  ) {
    final changed = template.deepCopy()..inRotation = favourite;
    final wp = context.read<WorkoutProvider>();
    return _change(template.id, [
      for (final t in shown) t.id == template.id ? changed : t,
    ], () => wp.saveTemplate(changed));
  }

  /// Where the next workout comes from: your own from nothing, the
  /// library, or a ready-made plan.
  Future<void> _add() async {
    final wp = context.read<WorkoutProvider>();
    final l = copy.library;
    final pick = await showModalBottomSheet<VoidCallback>(
      context: context,
      routeSettings: const RouteSettings(name: 'sheet/add-workout'),
      builder: (sheet) {
        Widget row(IconData icon, String label, VoidCallback open) => FlatRow(
          icon: icon,
          label: label,
          onTap: () => Navigator.pop(sheet, open),
        );
        return SafeArea(
          child: SheetScroll(
            top: SheetTop(title: l.addWorkout),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                row(
                  AppIcons.add,
                  l.newWorkout,
                  () =>
                      showTemplateEditor(context, template: null, provider: wp),
                ),
                row(AppIcons.addCircle, l.fromLibrary, () => _openAddPage(wp)),
                row(
                  AppIcons.manage,
                  l.plansHeading,
                  () => _openAddPage(wp, plans: true),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (mounted) pick?.call();
  }

  /// The library's workouts, or its plans, to add from; back here once
  /// one is in.
  /// Read first, so the page comes in whole rather than as a spinner.
  Future<void> _openAddPage(WorkoutProvider wp, {bool plans = false}) async {
    ListTemplateLibraryResponse? loaded;
    try {
      loaded = await wp.service.templateLibrary();
    } catch (_) {
      // The page reads it itself, and says if it can't.
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: plans ? 'page/plans' : 'page/add-workout',
        ),
        builder: (_) => ChangeNotifierProvider.value(
          value: wp,
          child: AddWorkoutPage(plans: plans, loaded: loaded),
        ),
      ),
    );
  }

  /// Asked about first: a workout deleted is gone.
  Future<void> _remove(WorkoutTemplate template) async {
    final wp = context.read<WorkoutProvider>();
    final t = copy.library;
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${t.delete} ${template.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(t.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(t.delete),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await _run(template.id, () => wp.deleteTemplate(template.id));
  }

  Widget _row(List<WorkoutTemplate> shown, int index) {
    final template = shown[index];
    final busy = _busy.contains(template.id);
    return TemplateRow(
      key: ValueKey(template.id),
      name: template.name,
      exercises: template.exercises,
      showLifts: true,
      expandable: false,
      inset: FlatSection.margin,
      onTap: busy ? null : () => _edit(template),
      leading: ReorderableDragStartListener(
        index: index,
        child: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Icon(AppIcons.drag, color: context.tokens.muted),
        ),
      ),
      actions: [
        SizedBox(
          width: _switchWidth,
          child: Semantics(
            label: copy.library.favourite,
            child: Switch(
              value: template.inRotation,
              onChanged: (on) => _setFavourite(shown, template, on),
            ),
          ),
        ),
        SizedBox(
          width: _binWidth,
          child: IconButton(
            tooltip: copy.library.delete,
            visualDensity: VisualDensity.compact,
            onPressed: busy ? null : () => _remove(template),
            icon: Icon(
              AppIcons.delete,
              size: 20,
              color: Theme.of(context).colorScheme.error,
            ),
          ),
        ),
      ],
    );
  }

  /// The columns at a row's end, for the switches' name over them.
  static const _switchWidth = 76.0;
  static const _binWidth = 40.0;

  /// Over the list: what a favourite is, and the switches' name.
  Widget _hint(BuildContext context) {
    final t = context.tokens;
    final small = TextStyle(fontSize: t.size.small, color: t.muted);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        0,
        FlatSection.margin - 8,
        10,
      ),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Text(copy.library.favouriteHint, style: small)),
          const SizedBox(width: 12),
          SizedBox(
            width: _switchWidth,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                copy.library.favourite,
                style: small.copyWith(color: t.text, fontWeight: t.weight.bold),
              ),
            ),
          ),
          const SizedBox(width: _binWidth),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final shown = _changed ?? wp.templates;
    final l = copy.library;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(AppIcons.back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: PageTitle(l.sheetTitle),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shown.isNotEmpty) _hint(context),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: shown.length,
              // newIndex is already adjusted for the removed item.
              onReorderItem: (from, to) => _reorder(shown, from, to),
              itemBuilder: (context, index) => _row(shown, index),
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
              child: FilledButton(onPressed: _add, child: Text(l.addWorkout)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Add workout: the ready-made plans (the one the rotation is already
/// says so), then the library workouts the user does not have, by group,
/// each saying what it would add to the rotation. One tap adds it (a plan
/// becomes the rotation; a workout goes into it) and goes back.
class AddWorkoutPage extends StatefulWidget {
  /// The ready-made plans instead: each a whole rotation, to use.
  final bool plans;

  /// The library, read before the page opened: shown from the first frame.
  final ListTemplateLibraryResponse? loaded;

  const AddWorkoutPage({super.key, this.plans = false, this.loaded});

  @override
  State<AddWorkoutPage> createState() => _AddWorkoutPageState();
}

class _AddWorkoutPageState extends State<AddWorkoutPage> {
  late Future<ListTemplateLibraryResponse> _library;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _library = context.read<WorkoutProvider>().service.templateLibrary();
  }

  /// Run [action] for [id], one at a time; back to the workouts once it's
  /// done, or saying so if it fails.
  Future<void> _run(String id, Future<void> Function() action) async {
    if (_busy.contains(id)) return;
    setState(() => _busy.add(id));
    try {
      await action();
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() => _busy.remove(id));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(sayError(e))));
      }
    }
  }

  /// A library workout, into the rotation.
  Future<void> _add(LibraryTemplate entry) {
    final wp = context.read<WorkoutProvider>();
    return _run(
      entry.id,
      () => wp.addLibraryTemplates([entry.id], inRotation: true),
    );
  }

  /// A ready-made plan as the rotation.
  Future<void> _apply(LibraryPlan plan) {
    final wp = context.read<WorkoutProvider>();
    return _run('plan:${plan.id}', () => wp.applyLibraryPlan(plan.id));
  }

  /// Below the list: the ready-made plans (the one the rotation is
  /// already says so), then the library workouts the user does not have
  /// ([addableIds], as the core says), by group, each added to the
  /// rotation with +, each saying what it would add.
  Widget _addSection(
    Set<String> addableIds,
    String currentPlanId,
    Map<String, List<String>> adds,
  ) {
    final l = copy.library;
    return FutureBuilder<ListTemplateLibraryResponse>(
      future: _library,
      initialData: widget.loaded,
      builder: (context, snap) {
        final library = snap.data;
        if (snap.hasError) return _Note(l.loadingFailed);
        if (library == null) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final entries = library.templates;
        if (entries.isEmpty) return _Note(l.empty);
        final names = {for (final e in entries) e.id: e.name};
        final addable = entries
            .where((e) => addableIds.contains(e.id))
            .toList();
        if (widget.plans) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final plan in library.plans)
                _PlanRow(
                  key: ValueKey('plan-${plan.id}'),
                  plan: plan,
                  workouts: [for (final id in plan.libraryIds) names[id] ?? id],
                  current: plan.id == currentPlanId,
                  onApply: _busy.contains('plan:${plan.id}')
                      ? null
                      : () => _apply(plan),
                ),
            ],
          );
        }
        if (addable.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in _grouped(addable).entries) ...[
              FlatHeading(group.key),
              for (final entry in group.value)
                TemplateRow(
                  name: entry.name,
                  blurb: entry.blurb,
                  exercises: entry.exercises,
                  showLifts: true,
                  inset: FlatSection.margin,
                  note: additionLine(adds[entry.id] ?? const []),
                  actions: [
                    IconButton(
                      tooltip: l.addToPlan,
                      visualDensity: VisualDensity.compact,
                      onPressed: _busy.contains(entry.id)
                          ? null
                          : () => _add(entry),
                      icon: const Icon(AppIcons.add, size: 20),
                    ),
                  ],
                ),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(AppIcons.back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: PageTitle(
          widget.plans ? copy.library.plansHeading : copy.library.fromLibrary,
        ),
      ),
      body: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 24,
        ),
        children: [
          _addSection(
            {...?wp.home?.addableLibraryIds},
            wp.home?.currentPlanId ?? '',
            additionsOf(wp.rotationCheck).library,
          ),
        ],
      ),
    );
  }
}

/// Entries by group label, in library order.
Map<String, List<LibraryTemplate>> _grouped(List<LibraryTemplate> entries) {
  final out = <String, List<LibraryTemplate>>{};
  for (final e in entries) {
    out.putIfAbsent(e.groupLabel, () => []).add(e);
  }
  return out;
}

/// A ready-made plan under Add: its name, its blurb and workouts, and
/// the button that makes it the rotation, or "Current" when it is.
class _PlanRow extends StatelessWidget {
  final LibraryPlan plan;
  final List<String> workouts;
  final bool current;
  final VoidCallback? onApply;

  const _PlanRow({
    super.key,
    required this.plan,
    required this.workouts,
    required this.current,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final l = copy.library;
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: t.hairline)),
      ),
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        6,
        FlatSection.margin - 8,
        6,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.name,
                  style: TextStyle(
                    fontSize: t.size.bodyLg,
                    fontWeight: t.weight.heavy,
                  ),
                ),
                Text(
                  workouts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: t.size.small, color: t.muted),
                ),
                if (plan.blurb.isNotEmpty)
                  Text(
                    plan.blurb,
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontStyle: FontStyle.italic,
                      color: t.muted,
                    ),
                  ),
              ],
            ),
          ),
          if (current)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                l.planCurrent,
                style: TextStyle(
                  fontSize: t.size.small,
                  fontWeight: t.weight.heavy,
                  color: t.primary,
                ),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: OutlinedButton(onPressed: onApply, child: Text(l.usePlan)),
            ),
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  const _Note(this.text);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: context.tokens.size.body,
          color: cs.onSurface.withValues(alpha: 0.6),
        ),
      ),
    );
  }
}
