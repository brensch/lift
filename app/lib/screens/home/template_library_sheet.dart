/// Your workouts, opened by the pencils on Home's workouts: one list of
/// them all, the favourites first and the rest greyed under them, each with
/// its drag handle, name and lifts, a heart that makes it a favourite or
/// not, and delete. A drag past the line between them does the same. Home suggests the next workout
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

/// The workouts as the page shows them: the favourites, then the rest.
typedef _Split = ({
  List<WorkoutTemplate> favourites,
  List<WorkoutTemplate> others,
});

class TemplateLibraryPage extends StatefulWidget {
  const TemplateLibraryPage({super.key});

  @override
  State<TemplateLibraryPage> createState() => _LibrarySheetState();
}

class _LibrarySheetState extends State<TemplateLibraryPage> {
  final Set<String> _busy = {};

  /// What was dragged or hearted, shown until the core's answer replaces
  /// it.
  _Split? _changed;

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

  /// Show [next] at once, and save it: the order, and how many of the
  /// first are favourites.
  Future<void> _change(_Split next) async {
    if (_busy.contains('__order__')) return;
    setState(() => _changed = next);
    final wp = context.read<WorkoutProvider>();
    await _run(
      '__order__',
      () => wp.reorderTemplates([
        for (final t in [...next.favourites, ...next.others]) t.id,
      ], rotationCount: next.favourites.length),
    );
    if (mounted) setState(() => _changed = null);
  }

  /// A row dragged elsewhere: above the line between the two it's a
  /// favourite, below it not.
  Future<void> _reorder(_Split shown, int from, int to) async {
    final rows = <WorkoutTemplate?>[...shown.favourites, null, ...shown.others];
    final moved = rows.removeAt(from);
    if (moved == null) return;
    rows.insert(to, moved);
    final line = rows.indexOf(null);
    await _change((
      favourites: rows.sublist(0, line).nonNulls.toList(),
      others: rows.sublist(line + 1).nonNulls.toList(),
    ));
  }

  /// [template]'s heart: in with the favourites, last, or out of them, at
  /// the top of the rest.
  Future<void> _heart(_Split shown, WorkoutTemplate template) {
    bool other(WorkoutTemplate t) => t.id != template.id;
    final favourite = shown.favourites.contains(template);
    return _change((
      favourites: [...shown.favourites.where(other), if (!favourite) template],
      others: [if (favourite) template, ...shown.others.where(other)],
    ));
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

  Widget _row(_Split shown, WorkoutTemplate template, int index) {
    final l = copy.library;
    final busy = _busy.contains(template.id);
    final favourite = index < shown.favourites.length;
    final cs = Theme.of(context).colorScheme;
    return Opacity(
      key: ValueKey(template.id),
      opacity: favourite ? 1 : 0.5,
      child: TemplateRow(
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
          IconButton(
            tooltip: favourite ? l.unfavourite : l.makeFavourite,
            onPressed: () => _heart(shown, template),
            icon: Icon(
              favourite ? AppIcons.favourite : AppIcons.heart,
              color: favourite ? cs.primary : null,
            ),
          ),
          IconButton(
            tooltip: l.delete,
            visualDensity: VisualDensity.compact,
            onPressed: busy ? null : () => _remove(template),
            icon: Icon(AppIcons.delete, size: 20, color: cs.error),
          ),
        ],
      ),
    );
  }

  /// A small plain line of text in the list's margin.
  Widget _label(String text, {Key? key, double top = 20}) {
    final t = context.tokens;
    return Padding(
      key: key,
      padding: EdgeInsets.fromLTRB(
        FlatSection.margin,
        top,
        FlatSection.margin,
        6,
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: t.size.small, color: t.muted),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wp = context.watch<WorkoutProvider>();
    final shown =
        _changed ??
        (
          favourites: wp.templates.where((t) => t.inRotation).toList(),
          others: wp.templates.where((t) => !t.inRotation).toList(),
        );
    final line = shown.favourites.length;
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
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.only(bottom: 24),
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: FlatSection.margin,
                    ),
                    child: Text(
                      l.favouriteHint,
                      style: TextStyle(
                        fontSize: context.tokens.size.body,
                        color: context.tokens.text,
                      ),
                    ),
                  ),
                  _label(l.favourites),
                  if (shown.favourites.isEmpty)
                    _label(l.favouritesEmpty, top: 4),
                ],
              ),
              // The favourites, the line between, then the rest.
              itemCount: line + 1 + shown.others.length,
              // newIndex is already adjusted for the removed item.
              onReorderItem: (from, to) => _reorder(shown, from, to),
              itemBuilder: (context, i) => i == line
                  ? shown.others.isEmpty
                        ? const SizedBox(key: ValueKey('line'), height: 24)
                        : _label(l.others, key: const ValueKey('line'))
                  : _row(
                      shown,
                      i < line
                          ? shown.favourites[i]
                          : shown.others[i - line - 1],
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
