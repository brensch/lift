/// The page History's filter button opens: gym bros, workouts and
/// exercises as groups of chips, and a button that shows what they leave.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart' show User;
import '../logic/history_filter.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/chip_shell.dart';
import '../widgets/common/flat.dart';
import '../widgets/user_square.dart';

/// One thing History can filter on: its [kind] and [value] (a user id,
/// template id or exercise key), how it reads, how many workouts have it,
/// and for a gym bro, them.
@immutable
class HistoryFilterOption {
  final HistoryFilterKind kind;
  final String value;
  final String label;
  final int count;
  final User? person;

  const HistoryFilterOption({
    required this.kind,
    required this.value,
    required this.label,
    required this.count,
    this.person,
  });
}

/// Open the filter page on [filter], offering [options]; [count] says how
/// many workouts a filter leaves, for its button. The filter it was
/// left with when its button was pressed, or null when closed without.
Future<HistoryFilter?> openHistoryFilter(
  BuildContext context, {
  required HistoryFilter filter,
  required List<HistoryFilterOption> options,
  required int Function(HistoryFilter) count,
}) => Navigator.of(context).push<HistoryFilter>(
  MaterialPageRoute(
    builder: (_) =>
        HistoryFilterScreen(filter: filter, options: options, count: count),
  ),
);

class HistoryFilterScreen extends StatefulWidget {
  final HistoryFilter filter;
  final List<HistoryFilterOption> options;
  final int Function(HistoryFilter) count;

  const HistoryFilterScreen({
    super.key,
    required this.filter,
    required this.options,
    required this.count,
  });

  @override
  State<HistoryFilterScreen> createState() => _HistoryFilterScreenState();
}

class _HistoryFilterScreenState extends State<HistoryFilterScreen> {
  late HistoryFilter _filter = widget.filter;
  String _search = '';

  static String _heading(HistoryFilterKind kind) => switch (kind) {
    HistoryFilterKind.person => copy.history.gymBros,
    HistoryFilterKind.workout => copy.history.workoutNames,
    HistoryFilterKind.lift => copy.history.exercises,
  };

  /// [kind]'s options, the search narrowing exercises; one that's on
  /// always stays.
  List<HistoryFilterOption> _of(HistoryFilterKind kind) {
    final query = _search.trim().toLowerCase();
    return [
      for (final o in widget.options)
        if (o.kind == kind &&
            (kind != HistoryFilterKind.lift ||
                query.isEmpty ||
                o.label.toLowerCase().contains(query) ||
                _filter.has(kind, o.value)))
          o,
    ];
  }

  void _toggle(HistoryFilterOption o) =>
      setState(() => _filter = _filter.toggled(o.kind, o.value));

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final shown = widget.count(_filter);
    final groups = [
      for (final kind in HistoryFilterKind.values)
        if (widget.options.any((o) => o.kind == kind)) kind,
    ];
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          key: const ValueKey('history-filter-close'),
          icon: const Icon(AppIcons.close),
          tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
          onPressed: () => Navigator.pop(context),
        ),
        title: PageTitle(copy.history.filter),
        actions: [
          TextButton(
            key: const ValueKey('history-filter-clear'),
            onPressed: _filter.isEmpty
                ? null
                : () => setState(() => _filter = HistoryFilter.none),
            child: Text(copy.history.clearFilters),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          for (final kind in groups) ...[
            Padding(
              padding: const EdgeInsets.only(top: 16, bottom: 10),
              child: SectionLabel(_heading(kind)),
            ),
            if (kind == HistoryFilterKind.lift)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  key: const ValueKey('history-filter-search'),
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: copy.history.searchExercises,
                    prefixIcon: const Icon(AppIcons.search, size: 20),
                    isDense: true,
                  ),
                ),
              ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in _of(kind))
                  HistoryFilterChip(
                    key: ValueKey('history-pick-${o.kind.name}-${o.value}'),
                    option: o,
                    selected: _filter.has(o.kind, o.value),
                    onTap: () => _toggle(o),
                  ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: FilledButton(
          key: const ValueKey('history-filter-show'),
          onPressed: () => Navigator.pop(context, _filter),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            textStyle: TextStyle(
              fontSize: t.size.bodyLg,
              fontWeight: t.weight.heavy,
            ),
          ),
          child: Text(
            shown == 1
                ? copy.history.showOne
                : copy.history.showWorkouts.replaceAll('{n}', '$shown'),
          ),
        ),
      ),
    );
  }
}

/// An option as a chip: a gym bro led by their emoji on their colour, then
/// its name and how many workouts have it.
class HistoryFilterChip extends StatelessWidget {
  final HistoryFilterOption option;
  final bool selected;
  final VoidCallback onTap;

  const HistoryFilterChip({
    super.key,
    required this.option,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final cs = Theme.of(context).colorScheme;
    final person = option.person;
    return ChipShell(
      selected: selected,
      onTap: onTap,
      padding: person == null
          ? const EdgeInsets.symmetric(horizontal: 12, vertical: 8)
          : const EdgeInsets.fromLTRB(4, 4, 12, 4),
      children: [
        if (person != null) ...[
          UserSquare(user: person, size: 28, emojiSize: t.size.body),
          const SizedBox(width: 8),
        ],
        Flexible(
          child: Text(
            option.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: t.size.body, fontWeight: t.weight.heavy),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          '${option.count}',
          style: TextStyle(
            fontSize: t.size.small,
            color: cs.onSurface.withValues(alpha: 0.6),
          ),
        ),
      ],
    );
  }
}
