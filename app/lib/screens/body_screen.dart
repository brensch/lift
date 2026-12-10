/// The Body page, from the menu: the body weight and whatever else the
/// person measures (a waist, an arm, body fat), each with its latest, its
/// change over the span and its chart. Record new, along the bottom,
/// takes every one at once.
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart' show BodyMeasure;
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/body_provider.dart';
import '../providers/settings_provider.dart';
import '../services/error_modal_service.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import 'open_loaded.dart';
import 'reload_on_account_change.dart';
import 'body_record_screen.dart'
    show MeasureFields, isMeasureName, openBodyRecord;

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

class BodyScreen extends StatefulWidget {
  const BodyScreen({super.key});

  @override
  State<BodyScreen> createState() => _BodyScreenState();
}

class _BodyScreenState extends State<BodyScreen> with ReloadOnAccountChange {
  int _windowIdx = 0; // All, the first

  @override
  void reload() => context.read<BodyProvider>().load();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final body = context.watch<BodyProvider>();
    final c = copy.body;

    // The weight in the person's unit, then each measure in its own.
    final weights = [
      for (final r in body.readings)
        _Reading(
          DateTime.fromMillisecondsSinceEpoch(r.measuredAtMs.toInt()),
          isMetricUnit(unit) ? r.weightKg : kilogramsToPounds(r.weightKg),
        ),
    ];
    List<_Reading> readingsOf(BodyMeasure m) => [
      for (final r in m.readings)
        _Reading(
          DateTime.fromMillisecondsSinceEpoch(r.measuredAtMs.toInt()),
          r.value,
        ),
    ];
    // One span for every chart, so their dates line up: the window, or for
    // all time from the first thing measured.
    final firsts = [
      if (weights.isNotEmpty) weights.first.date,
      for (final m in body.measures)
        if (m.readings.isNotEmpty)
          DateTime.fromMillisecondsSinceEpoch(
            m.readings.first.measuredAtMs.toInt(),
          ),
    ];
    final (:from, :to) = chartSpan(
      _windowIdx,
      firsts.isEmpty ? null : firsts.reduce((a, b) => a.isBefore(b) ? a : b),
    );

    return Scaffold(
      appBar: AppBar(title: PageTitle(c.title)),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton(
            key: const ValueKey('body-record'),
            onPressed: () => openBodyRecord(context),
            child: Text(c.record),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FlatTabs(
            labels: [for (final w in chartWindows) w.label],
            selected: _windowIdx,
            onSelect: (i) => setState(() => _windowIdx = i),
          ),
          _MeasureRow(
            key: const ValueKey('body-weight'),
            name: c.weight,
            unit: weightUnitSuffix(unit),
            history: weights,
            color: t.series.first,
            from: from,
            to: to,
            onTap: () => openBodyRecord(context),
          ),
          for (final (i, m) in body.measures.indexed)
            _MeasureRow(
              key: ValueKey('body-measure-${m.id}'),
              name: m.name,
              unit: m.unit,
              history: readingsOf(m),
              color: t.series[(i + 1) % t.series.length],
              from: from,
              to: to,
              onTap: () => _edit(m),
            ),
          if (body.measures.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                c.addHint,
                style: TextStyle(fontSize: t.size.small, color: t.muted),
              ),
            ),
        ],
      ),
    );
  }

  /// Change [m]'s name or unit, or stop measuring it.
  Future<void> _edit(BodyMeasure m) async {
    final body = context.read<BodyProvider>();
    final edited = await showDialog<_Edit>(
      context: context,
      builder: (_) => _EditDialog(
        measure: m,
        taken: {
          for (final other in body.measures)
            if (other.id != m.id) other.name.toLowerCase(),
        },
      ),
    );
    if (edited == null || !mounted) return;
    try {
      if (edited.remove) {
        await body.removeMeasure(m.id);
      } else {
        await body.editMeasure(m.id, edited.name, edited.unit);
      }
    } catch (e) {
      ErrorModalService.showError(
        copy.bodyRecord.failed.replaceAll('{error}', '$e'),
      );
    }
  }
}

/// One thing measured: its name, the change over the span and the latest,
/// then its chart and when it was last measured, or that it hasn't been.
class _MeasureRow extends StatelessWidget {
  final String name;
  final String unit;

  /// Every reading, oldest first, whatever the span.
  final List<_Reading> history;
  final Color color;
  final DateTime from;
  final DateTime to;
  final VoidCallback onTap;

  const _MeasureRow({
    super.key,
    required this.name,
    required this.unit,
    required this.history,
    required this.color,
    required this.from,
    required this.to,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final points = history
        .where((p) => !p.date.isBefore(from) && !p.date.isAfter(to))
        .toList();
    final change = points.length < 2
        ? 0.0
        : points.last.value - points.first.value;
    final changeText = change.abs() < 0.05
        ? ''
        : '${change > 0 ? '+' : '−'}${measureValueText(change.abs())}';
    final latest = history.isEmpty ? null : history.last;
    final withUnit = unit.isEmpty ? '' : ' $unit';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: t.weight.bold,
                        fontSize: t.size.bodyLg,
                        color: t.text,
                      ),
                    ),
                  ),
                  if (changeText.isNotEmpty) ...[
                    Text(
                      changeText,
                      style: t.mono(
                        TextStyle(
                          color: t.muted,
                          fontSize: t.size.small,
                          fontWeight: t.weight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    latest == null
                        ? copy.body.notMeasured
                        : '${measureValueText(latest.value)}$withUnit',
                    style: latest == null
                        ? TextStyle(fontSize: t.size.body, color: t.muted)
                        : t.mono(
                            TextStyle(
                              fontWeight: t.weight.bold,
                              fontSize: t.size.title,
                              color: color,
                            ),
                          ),
                  ),
                ],
              ),
              if (latest != null) ...[
                const SizedBox(height: 6),
                // The chart, then beside it when it was last measured, level
                // with the dots rather than the dates.
                Row(
                  children: [
                    Expanded(
                      child: points.isEmpty
                          ? const SizedBox.shrink()
                          : SizedBox(
                              height: 56,
                              child: _Chart(
                                points: points,
                                history: history,
                                color: color,
                                from: from,
                                to: to,
                              ),
                            ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      copy.body.measured.replaceAll(
                        '{date}',
                        dayDate(latest.date),
                      ),
                      key: key is ValueKey<String>
                          ? ValueKey(
                              '${(key as ValueKey<String>).value}-measured',
                            )
                          : null,
                      style: TextStyle(
                        fontSize: t.size.caption,
                        fontWeight: t.weight.heavy,
                        color: t.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// What the edit dialog decided: a new name and unit, or to remove it.
typedef _Edit = ({String name, String unit, bool remove});

class _EditDialog extends StatefulWidget {
  final BodyMeasure measure;

  /// The other measures' names, lower case: one of them can't be taken.
  final Set<String> taken;
  const _EditDialog({required this.measure, required this.taken});

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _name = TextEditingController(text: widget.measure.name);
  late final _unit = TextEditingController(text: widget.measure.unit);

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  Future<void> _remove() async {
    final c = copy.body;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(c.removeTitle.replaceAll('{name}', widget.measure.name)),
        content: Text(c.removeBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(c.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(c.remove),
          ),
        ],
      ),
    );
    if (sure == true && mounted) {
      Navigator.of(context).pop<_Edit>((name: '', unit: '', remove: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.body;
    final name = _name.text.trim();
    final ok = isMeasureName(name, widget.taken);
    return AlertDialog(
      title: Text(c.editTitle),
      content: MeasureFields(name: _name, unit: _unit, onChanged: setState),
      actions: [
        TextButton(
          key: const ValueKey('body-measure-remove'),
          onPressed: _remove,
          child: Text(c.remove),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(c.cancel),
        ),
        FilledButton(
          onPressed: ok
              ? () => Navigator.of(context).pop<_Edit>((
                  name: name,
                  unit: _unit.text.trim(),
                  remove: false,
                ))
              : null,
          child: Text(c.save),
        ),
      ],
    );
  }
}

class _Reading {
  final DateTime date;
  final double value;
  _Reading(this.date, this.value);
}

/// One measure's readings, a dot each, placed by
/// date between [from] and [to], the same span for every row, with dates
/// along the bottom. The row's InkWell owns the tap.
class _Chart extends StatelessWidget {
  /// The span's points: they fit the y axis.
  final List<_Reading> points;

  /// Every point, whatever the span: what is plotted.
  final List<_Reading> history;
  final Color color;
  final DateTime from;
  final DateTime to;
  const _Chart({
    required this.points,
    required this.history,
    required this.color,
    required this.from,
    required this.to,
  });

  /// Days since the epoch: the x axis, the same for every span and row.
  static double _x(DateTime d) =>
      d.millisecondsSinceEpoch / Duration.millisecondsPerDay;

  /// The latest dot's radius: the largest drawn.
  static const _dotRadius = 3.5;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // The span's points fit the y axis; every session is plotted, so a new
    // span pans and zooms the same dots rather than morphing them.
    final pts = points;
    final all = history;
    // A dot a session: the gaps between them are the time off.
    final spots = [
      for (var i = 0; i < all.length; i++)
        ScatterSpot(
          _x(all[i].date),
          all[i].value,
          dotPainter: FlDotCirclePainter(
            radius: i == all.length - 1 ? _dotRadius : 2,
            color: color,
            strokeWidth: 0,
          ),
        ),
    ];
    final start = _x(from);
    final end = _x(to);
    final span = end - start;
    final minW = pts.map((p) => p.value).reduce((a, b) => a < b ? a : b);
    final maxW = pts.map((p) => p.value).reduce((a, b) => a > b ? a : b);
    final pad = ((maxW - minW) * 0.25).clamp(2.0, double.infinity);
    final withYear = span > 330;
    final labels = spanAxisLabels(from, to, withYear: withYear);

    return LayoutBuilder(
      builder: (context, box) {
        // A dot's width of room past each end, so one weighed just now
        // (at the right edge) is drawn whole rather than cut in half.
        const room = _dotRadius + 1;
        final padX = box.maxWidth > 2 * room
            ? span * room / (box.maxWidth - 2 * room)
            : 0.0;
        return ScatterChart(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeInOutCubic,
          ScatterChartData(
            scatterSpots: spots,
            minX: start - padX,
            maxX: end + padX,
            // The dates count from the span's start: one there, mid-span,
            // the end. None at the padded edges.
            baselineX: start,
            clipData: const FlClipData.all(),
            minY: minW - pad,
            maxY: maxW + pad,
            gridData: const FlGridData(show: false),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 16,
                  interval: span / 2,
                  minIncluded: false,
                  maxIncluded: false,
                  getTitlesWidget: (v, meta) {
                    final i = ((v - start) / (span / 2)).round().clamp(0, 2);
                    final label = labels[i];
                    if (label == null) return const SizedBox.shrink();
                    return SideTitleWidget(
                      meta: meta,
                      space: 2,
                      fitInside: SideTitleFitInsideData.fromTitleMeta(meta),
                      child: Text(
                        label,
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: context.tokens.size.caption,
                          color: cs.tertiary,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            scatterTouchData: ScatterTouchData(enabled: false),
          ),
        );
      },
    );
  }
}
