/// One thing measured, from Body: its latest, its chart over the span
/// picked and every reading, newest first. One of the person's own can be
/// renamed or stopped here; the weight can be read from Health.
library;

import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/say_error.dart';
import '../gen/copy.dart';
import '../logic/utils.dart';
import '../logic/weight_units.dart';
import '../providers/auth_provider.dart';
import '../providers/body_provider.dart';
import '../providers/settings_provider.dart';
import '../services/error_modal_service.dart';
import '../services/health_service.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import '../widgets/common/flat.dart';
import '../widgets/sort_table.dart' show TrendPoint;
import 'body_record_screen.dart' show MeasureFields, isMeasureName;
import 'body_screen.dart';

/// Open [id]'s page ([weightMeasureId] for the weight): Body has read it.
Future<void> openBodyMeasure(BuildContext context, String id) =>
    context.push('/body/measure/$id');

class BodyMeasureScreen extends StatefulWidget {
  final String id;
  const BodyMeasureScreen({super.key, required this.id});

  @override
  State<BodyMeasureScreen> createState() => _BodyMeasureScreenState();
}

class _BodyMeasureScreenState extends State<BodyMeasureScreen> {
  int _windowIdx = 0; // All, the first

  /// Change its name or unit.
  Future<void> _edit(BodySeries s) async {
    final body = context.read<BodyProvider>();
    final edited = await showDialog<({String name, String unit})>(
      context: context,
      builder: (_) => _EditDialog(
        name: s.name,
        unit: s.unit,
        taken: {
          for (final m in body.measures)
            if (m.id != s.id) m.name.toLowerCase(),
        },
      ),
    );
    if (edited == null) return;
    try {
      await body.editMeasure(s.id, edited.name, edited.unit);
    } catch (e) {
      ErrorModalService.showError(
        copy.bodyRecord.failed.replaceAll('{error}', sayError(e)),
      );
    }
  }

  /// The weight from Health, saying what came of it.
  Future<void> _syncWeight() async {
    final c = copy.body;
    final messenger = ScaffoldMessenger.of(context);
    final unit = context.read<SettingsProvider>().weightUnit;
    final synced = await context.read<BodyProvider>().syncFromHealth(ask: true);
    if (!mounted) return;
    final said = switch (synced) {
      BodyWeightSynced(:final kg) => c.synced.replaceAll(
        '{weight}',
        bodyWeightText(kg, unit),
      ),
      BodyWeightYoursIsNewer(:final kg) => c.yoursNewer.replaceAll(
        '{weight}',
        bodyWeightText(kg, unit),
      ),
      BodyWeightNotInHealth() => c.notInHealth,
      BodyWeightSyncFailed() => c.syncFailed,
    };
    messenger.showSnackBar(SnackBar(content: Text(said)));
  }

  /// Stop measuring it, once asked: its readings go too.
  Future<void> _remove(BodySeries s) async {
    final c = copy.body;
    final body = context.read<BodyProvider>();
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(c.removeTitle.replaceAll('{name}', s.name)),
        content: Text(c.removeBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(c.cancel),
          ),
          FilledButton(
            key: const ValueKey('body-measure-remove-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(c.remove),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    // Off the page first: it is gone once removed.
    context.pop();
    try {
      await body.removeMeasure(s.id);
    } catch (e) {
      ErrorModalService.showError(
        copy.bodyRecord.failed.replaceAll('{error}', sayError(e)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.body;
    final unit = context.watch<SettingsProvider>().weightUnit;
    final body = context.watch<BodyProvider>();
    final s = BodySeries.all(
      body,
      unit,
    ).where((s) => s.id == widget.id).firstOrNull;
    if (s == null) return Scaffold(appBar: AppBar());
    final own = s.id != weightMeasureId;
    final readings = s.readings;
    final latest = readings.lastOrNull;
    final (:from, :to) = chartSpan(_windowIdx, readings.firstOrNull?.at);
    final span = s.within(from, to);
    final color = t.series.first;
    final withUnit = s.unit.isEmpty ? '' : ' ${s.unit}';

    return Scaffold(
      appBar: AppBar(
        title: PageTitle(s.name),
        actions: [
          if (own) ...[
            IconButton(
              key: const ValueKey('body-measure-edit'),
              icon: const Icon(AppIcons.edit),
              tooltip: c.edit,
              onPressed: () => _edit(s),
            ),
            IconButton(
              key: const ValueKey('body-measure-remove'),
              icon: const Icon(AppIcons.delete),
              tooltip: c.remove,
              onPressed: () => _remove(s),
            ),
          ] else if (HealthService.available)
            IconButton(
              key: const ValueKey('body-weight-sync'),
              icon: const Icon(AppIcons.refresh),
              tooltip: c.sync,
              onPressed: _syncWeight,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          FlatSection(
            child: latest == null
                ? Text(
                    c.notMeasured,
                    style: TextStyle(fontSize: t.size.body, color: t.muted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${measureValueText(latest.value)}$withUnit',
                        key: const ValueKey('body-measure-latest'),
                        style: t.mono(
                          TextStyle(
                            fontSize: t.size.headline,
                            fontWeight: t.weight.bold,
                            color: color,
                          ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        c.measured.replaceAll('{date}', dayDate(latest.at)),
                        key: const ValueKey('body-measure-measured'),
                        style: TextStyle(
                          fontSize: t.size.caption,
                          fontWeight: t.weight.heavy,
                          color: t.muted,
                        ),
                      ),
                    ],
                  ),
          ),
          if (latest != null) ...[
            FlatTabs(
              labels: [for (final w in chartWindows) w.label],
              selected: _windowIdx,
              onSelect: (i) => setState(() => _windowIdx = i),
            ),
            if (span.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: SizedBox(
                  key: const ValueKey('body-measure-chart'),
                  height: 160,
                  child: _Chart(
                    points: span,
                    history: readings,
                    color: color,
                    from: from,
                    to: to,
                  ),
                ),
              ),
            FlatHeading(c.readings),
            for (final r in readings.reversed)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: t.hairline)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        dayDate(r.at),
                        style: TextStyle(fontSize: t.size.body, color: t.text),
                      ),
                    ),
                    Text(
                      '${measureValueText(r.value)}$withUnit',
                      style: TextStyle(
                        fontSize: t.size.body,
                        color: t.text,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _EditDialog extends StatefulWidget {
  final String name;
  final String unit;

  /// The other measures' names, lower case: one of them can't be taken.
  final Set<String> taken;
  const _EditDialog({
    required this.name,
    required this.unit,
    required this.taken,
  });

  @override
  State<_EditDialog> createState() => _EditDialogState();
}

class _EditDialogState extends State<_EditDialog> {
  late final _name = TextEditingController(text: widget.name);
  late final _unit = TextEditingController(text: widget.unit);

  @override
  void dispose() {
    _name.dispose();
    _unit.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = copy.body;
    final name = _name.text.trim();
    return AlertDialog(
      title: Text(c.editTitle),
      content: MeasureFields(name: _name, unit: _unit, onChanged: setState),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(c.cancel),
        ),
        FilledButton(
          key: const ValueKey('body-measure-save'),
          onPressed: isMeasureName(name, widget.taken)
              ? () => Navigator.of(
                  context,
                ).pop((name: name, unit: _unit.text.trim()))
              : null,
          child: Text(c.save),
        ),
      ],
    );
  }
}

/// The readings, a dot each, placed by date between [from] and [to], with
/// dates along the bottom.
class _Chart extends StatelessWidget {
  /// The span's points: they fit the y axis.
  final List<TrendPoint> points;

  /// Every point, whatever the span: what is plotted.
  final List<TrendPoint> history;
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
          _x(all[i].at),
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
