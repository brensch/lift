/// The Body page, from the menu: the body weight and whatever else the
/// person measures (a waist, an arm, body fat), as a table like Lifts': a
/// row each with its trend over the span, its latest, its change and how
/// long ago it was measured. Record new, at the top, takes every one at
/// once; a row opens its own page.
library;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/body_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/sort_table.dart';
import 'body_measure_screen.dart';
import 'body_record_screen.dart' show openBodyRecord;
import 'open_loaded.dart';
import 'reload_on_account_change.dart';

/// Open Body with what the account holds read first ([openLoaded]).
Future<void> openBody(BuildContext context) {
  final body = context.read<BodyProvider>();
  return openLoaded(context, '/body', () async {
    await body.load();
    return null;
  });
}

/// A measure's value as it is shown: at most one decimal, none when whole.
String measureValueText(double value) {
  final rounded = (value * 10).round() / 10;
  return rounded == rounded.roundToDouble()
      ? '${rounded.round()}'
      : rounded.toStringAsFixed(1);
}

/// The id the body weight goes by beside the measures'.
const weightMeasureId = 'weight';

/// One thing measured, as the pages show it: its name and unit, and its
/// readings oldest first, the weight's in the person's unit.
class BodySeries {
  final String id;
  final String name;
  final String unit;
  final List<TrendPoint> readings;
  const BodySeries(this.id, this.name, this.unit, this.readings);

  /// The weight, then each measure, in the order they were added.
  static List<BodySeries> all(BodyProvider body, WeightUnit unit) => [
    BodySeries(weightMeasureId, copy.body.weight, weightUnitSuffix(unit), [
      for (final r in body.readings)
        (
          at: DateTime.fromMillisecondsSinceEpoch(r.measuredAtMs.toInt()),
          value: isMetricUnit(unit)
              ? r.weightKg.toDouble()
              : kilogramsToPounds(r.weightKg),
        ),
    ]),
    for (final m in body.measures)
      BodySeries(m.id, m.name, m.unit, [
        for (final r in m.readings)
          (
            at: DateTime.fromMillisecondsSinceEpoch(r.measuredAtMs.toInt()),
            value: r.value.toDouble(),
          ),
      ]),
  ];

  /// The readings between [from] and [to].
  List<TrendPoint> within(DateTime from, DateTime to) => [
    for (final r in readings)
      if (!r.at.isBefore(from) && !r.at.isAfter(to)) r,
  ];
}

/// The table's columns, left to right: what a header tap sorts by.
enum _Col { name, now, change, last }

List<SortColumn> _columns() => [
  for (final c in _Col.values)
    SortColumn(
      c.name,
      switch (c) {
        _Col.name => copy.body.colName,
        _Col.now => copy.body.colNow,
        _Col.change => copy.body.colChange,
        _Col.last => copy.body.colLast,
      },
      // Change's heading is the longest, with room for its caret.
      width: switch (c) {
        _Col.name => null,
        _Col.now => 52,
        _Col.change => 68,
        _Col.last => 40,
      },
    ),
];

class BodyScreen extends StatefulWidget {
  const BodyScreen({super.key});

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen> with ReloadOnAccountChange {
  int _windowIdx = 0; // All, the first

  /// Null: the weight first, then the measures in the order they were
  /// added.
  _Col? _sortBy;
  bool _descending = true;

  @override
  void reload() => context.read<BodyProvider>().load();

  void _sortOn(String id) => setState(() {
    final col = _Col.values.byName(id);
    if (_sortBy == col) {
      _descending = !_descending;
    } else {
      _sortBy = col;
      _descending = col != _Col.name;
    }
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final body = context.watch<BodyProvider>();
    final c = copy.body;
    final series = BodySeries.all(body, unit);

    // One span for every row: the window, or for all time from the first
    // thing measured.
    final firsts = [
      for (final s in series)
        if (s.readings.isNotEmpty) s.readings.first.at,
    ];
    final (:from, :to) = chartSpan(
      _windowIdx,
      firsts.isEmpty ? null : firsts.reduce((a, b) => a.isBefore(b) ? a : b),
    );
    double change(BodySeries s) {
      final span = s.within(from, to);
      return span.length < 2 ? 0 : span.last.value - span.first.value;
    }

    final rows = [...series];
    final by = _sortBy;
    if (by != null) {
      // Never measured: last, whichever way.
      final never = DateTime.fromMillisecondsSinceEpoch(0);
      int compare(BodySeries a, BodySeries b) => switch (by) {
        _Col.name => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        _Col.now =>
          (a.readings.lastOrNull?.value ?? double.negativeInfinity).compareTo(
            b.readings.lastOrNull?.value ?? double.negativeInfinity,
          ),
        _Col.change => change(a).compareTo(change(b)),
        _Col.last => (a.readings.lastOrNull?.at ?? never).compareTo(
          b.readings.lastOrNull?.at ?? never,
        ),
      };
      rows.sort((a, b) => _descending ? compare(b, a) : compare(a, b));
    }

    final columns = _columns();
    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: FilledButton(
                key: const ValueKey('body-record'),
                onPressed: () => openBodyRecord(context),
                child: Text(c.record),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: FlatTabs(
              labels: [for (final w in chartWindows) w.label],
              selected: _windowIdx,
              onSelect: (i) => setState(() => _windowIdx = i),
            ),
          ),
          SliverPersistentHeader(
            pinned: true,
            delegate: SortTableHeader(
              columns: columns,
              sortBy: _sortBy?.name,
              descending: _descending,
              onSort: _sortOn,
              background: Theme.of(context).scaffoldBackgroundColor,
              keyPrefix: 'body',
            ),
          ),
          SliverList.builder(
            itemCount: rows.length,
            itemBuilder: (context, i) {
              final s = rows[i];
              final latest = s.readings.lastOrNull;
              final d = change(s);
              return SortTableRow(
                key: ValueKey('body-${s.id}'),
                columns: columns,
                name: s.name,
                unit: s.unit,
                trend: s.within(from, to),
                cells: [
                  latest == null ? '–' : measureValueText(latest.value),
                  d.abs() < 0.05
                      ? '–'
                      : '${d > 0 ? '+' : '−'}${measureValueText(d.abs())}',
                  latest == null ? '–' : agoText(latest.at),
                ],
                onTap: () => openBodyMeasure(context, s.id),
              );
            },
          ),
          if (body.measures.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Text(
                  c.addHint,
                  style: TextStyle(fontSize: t.size.small, color: t.muted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
