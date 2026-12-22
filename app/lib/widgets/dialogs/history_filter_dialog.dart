/// Pick History's filters: the people trained with, the workouts and the
/// lifts, ticked in any mix.
library;

import 'package:material_ui/material_ui.dart';

import '../../gen/copy.dart';
import '../../logic/history_filter.dart';
import '../../theme/theme_spec.dart';
import '../common/flat.dart';

/// One thing to filter on: its [value] in the filter, its [label] on screen.
typedef HistoryFilterOption = ({String value, String label});

/// The filter picked from [options], starting from [filter]; null when the
/// dialog is put away without Done.
Future<HistoryFilter?> pickHistoryFilter(
  BuildContext context, {
  required HistoryFilter filter,
  required Map<HistoryFilterKind, List<HistoryFilterOption>> options,
}) => showDialog<HistoryFilter>(
  context: context,
  builder: (_) => _HistoryFilterDialog(filter: filter, options: options),
);

class _HistoryFilterDialog extends StatefulWidget {
  final HistoryFilter filter;
  final Map<HistoryFilterKind, List<HistoryFilterOption>> options;
  const _HistoryFilterDialog({required this.filter, required this.options});

  @override
  State<_HistoryFilterDialog> createState() => _HistoryFilterDialogState();
}

class _HistoryFilterDialogState extends State<_HistoryFilterDialog> {
  late HistoryFilter _filter = widget.filter;

  static String _heading(HistoryFilterKind kind) => switch (kind) {
    HistoryFilterKind.person => copy.history.trainedWith,
    HistoryFilterKind.workout => copy.history.workoutNames,
    HistoryFilterKind.lift => copy.history.lifts,
  };

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return AlertDialog(
      title: Text(
        copy.history.filter,
        style: TextStyle(fontWeight: t.weight.heavy),
      ),
      contentPadding: const EdgeInsets.only(top: 12),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final kind in HistoryFilterKind.values)
              if (widget.options[kind] case final options?
                  when options.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
                  child: SectionLabel(_heading(kind)),
                ),
                for (final option in options)
                  CheckboxListTile(
                    key: ValueKey('history-pick-${kind.name}-${option.value}'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                    title: Text(
                      option.label,
                      style: TextStyle(
                        fontWeight: t.weight.bold,
                        color: t.text,
                      ),
                    ),
                    value: _filter.has(kind, option.value),
                    onChanged: (_) => setState(
                      () => _filter = _filter.toggled(kind, option.value),
                    ),
                  ),
              ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _filter.isEmpty
              ? null
              : () => setState(() => _filter = HistoryFilter.none),
          child: Text(copy.history.clearFilters),
        ),
        FilledButton(
          key: const ValueKey('history-filter-done'),
          onPressed: () => Navigator.pop(context, _filter),
          child: Text(copy.history.done),
        ),
      ],
    );
  }
}
