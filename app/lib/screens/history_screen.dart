import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../gen/workout/v1/group.pb.dart' show SessionRoster;
import '../gen/workout/v1/workout.pb.dart';
import '../gen/workout/v1/settings.pbenum.dart';
import '../logic/exercise_blocks.dart';
import '../logic/exercises.dart';
import '../logic/history_filter.dart';
import '../logic/utils.dart';
import '../gen/copy.dart';
import 'reload_on_account_change.dart';
import '../logic/session_state.dart';
import '../logic/weight_units.dart';
import '../providers/settings_provider.dart';
import '../services/grpc_client.dart';
import '../services/account_sync.dart';
import '../services/server_fill.dart';
import '../services/workout_service.dart';
import '../widgets/common/flat.dart';
import '../widgets/dialogs/history_filter_dialog.dart';
import '../theme/theme_spec.dart';
import '../theme/app_icons.dart';
import 'completed_workout_screen.dart';
import 'open_loaded.dart';
import '../logic/clock.dart';

/// What History opens with: the finished workouts, newest first, and who
/// each group session among them was with, as this phone keeps it.
class HistoryLoaded {
  final List<WorkoutWithSummary> workouts;
  final List<SessionRoster> rosters;
  const HistoryLoaded(this.workouts, this.rosters);

  /// Both, from the core.
  static Future<HistoryLoaded> read(WorkoutServiceWrapper service) async {
    final workouts = await service.listWorkoutSummaries();
    final sessions = _sessionIds(workouts.map((w) => w.workout));
    return HistoryLoaded(
      workouts,
      sessions.isEmpty ? const [] : await service.keptSessionRosters(sessions),
    );
  }
}

Set<String> _sessionIds(Iterable<Workout> workouts) => {
  for (final w in workouts)
    if (w.sessionId.isNotEmpty) w.sessionId,
};

/// Open History loaded ([openLoaded]), showing the workouts [filter]
/// lets through; its filters can be changed there, and Back comes back.
Future<void> openHistory(
  BuildContext context, {
  HistoryFilter filter = HistoryFilter.none,
}) {
  final service = context.read<WorkoutServiceWrapper>();
  return openLoaded(
    context,
    Uri(
      path: '/history',
      queryParameters: filter.isEmpty ? null : filter.query,
    ).toString(),
    () => HistoryLoaded.read(service),
  );
}

class HistoryScreen extends StatefulWidget {
  /// The workouts, read before the page opened (see [openHistory]).
  final HistoryLoaded? loaded;

  /// The filter the page opens with; none shows every workout.
  final HistoryFilter? filter;

  const HistoryScreen({super.key, this.loaded, this.filter});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with ReloadOnAccountChange {
  late HistoryFilter _filter = widget.filter ?? HistoryFilter.none;
  List<_HistoryItem>? _items;

  /// Who each group session was with (the durable roster, minus you), by
  /// session id.
  Map<String, List<User>> _partners = const {};

  /// Everyone trained with: each one's name, by user id, as the newest
  /// workout with them has it.
  Map<String, String> _names = const {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    final loaded = widget.loaded;
    if (loaded == null) {
      _load();
    } else {
      _show(loaded);
      _fillRosters();
    }
  }

  @override
  void reload() => _load();

  Future<void> _load() async {
    final service = context.read<WorkoutServiceWrapper>();
    final HistoryLoaded loaded;
    try {
      // Each finished workout with its summary (volume, working sets,
      // exercises), from the core. Newest first already.
      loaded = await HistoryLoaded.read(service);
    } catch (e) {
      debugPrint('Error loading history: $e');
      if (mounted) setState(() => _isLoading = false);
      return;
    }
    if (!mounted) return;
    setState(() => _show(loaded));
    await _fillRosters();
  }

  /// [loaded] as the page's items and partners.
  void _show(HistoryLoaded loaded) {
    _items = [
      for (final ws in loaded.workouts)
        _HistoryItem(
          workout: ws.workout,
          volume: ws.summary.totalVolume,
          workingSets: ws.summary.workingSets,
          exercises: ws.summary.exercises.map((e) => e.exercise).toList(),
        ),
    ];
    _showRosters(loaded.rosters);
    _isLoading = false;
  }

  void _showRosters(List<SessionRoster> rosters) {
    _partners = {for (final r in rosters) r.sessionId: r.partners};
    final names = <String, String>{};
    for (final item in _items ?? const <_HistoryItem>[]) {
      for (final u in _partners[item.workout.sessionId] ?? const <User>[]) {
        if (u.name.isNotEmpty) names.putIfAbsent(u.id, () => u.name);
      }
    }
    _names = names;
  }

  /// The rosters as the server has them now, kept for the next open and
  /// for each workout's page.
  Future<void> _fillRosters() async {
    final grpc = context.read<GrpcClient>();
    final service = context.read<WorkoutServiceWrapper>();
    final sessionIds = _sessionIds(
      (_items ?? const <_HistoryItem>[]).map((i) => i.workout),
    );
    if (sessionIds.isEmpty || !context.read<AccountSync>().connected) return;
    try {
      if (!await ServerFill.rosters(service, grpc, sessionIds)) return;
      final rosters = await service.keptSessionRosters(sessionIds);
      if (mounted) setState(() => _showRosters(rosters));
    } catch (_) {
      // Best effort: the list is whole with the ones kept.
    }
  }

  /// The items the filter lets through, newest first.
  List<_HistoryItem> _shown() => [
    for (final item in _items ?? const <_HistoryItem>[])
      if (_filter.matches(
        name: item.workout.name,
        people: {
          for (final u in _partners[item.workout.sessionId] ?? const <User>[])
            u.id,
        },
        lifts: item.exercises.toSet(),
      ))
        item,
  ];

  /// How [value] of [kind] reads on its chip and in the picker.
  String _label(HistoryFilterKind kind, String value) => switch (kind) {
    HistoryFilterKind.person => _names[value] ?? copy.history.someone,
    HistoryFilterKind.workout => value,
    HistoryFilterKind.lift => exerciseName(value),
  };

  /// What the picker offers: everyone trained with, every workout's name
  /// and every lift done, by name, and whatever the filter is on besides.
  Map<HistoryFilterKind, List<HistoryFilterOption>> _options() {
    final items = _items ?? const <_HistoryItem>[];
    final values = {
      HistoryFilterKind.person: {..._names.keys},
      HistoryFilterKind.workout: {
        for (final i in items)
          if (i.workout.name.isNotEmpty) i.workout.name,
      },
      HistoryFilterKind.lift: {for (final i in items) ...i.exercises},
    };
    return {
      for (final MapEntry(key: kind, value: offered) in values.entries)
        kind:
            [
              for (final value in {...offered, ..._filter.of(kind)})
                (value: value, label: _label(kind, value)),
            ]..sort(
              (a, b) => a.label.toLowerCase().compareTo(b.label.toLowerCase()),
            ),
    };
  }

  Future<void> _pickFilter() async {
    final picked = await pickHistoryFilter(
      context,
      filter: _filter,
      options: _options(),
    );
    if (picked != null && mounted) setState(() => _filter = picked);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final unit = context.watch<SettingsProvider>().weightUnit;

    Widget scaffold(Widget body) => Scaffold(
      appBar: AppBar(title: PageTitle(copy.history.title)),
      body: body,
    );

    if (_isLoading) {
      return scaffold(const Center(child: CircularProgressIndicator()));
    }
    if (_items == null || _items!.isEmpty) {
      return scaffold(
        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '🗒️',
                style: TextStyle(fontSize: context.tokens.size.display),
              ),
              const SizedBox(height: 12),
              Text(
                copy.history.empty,
                style: TextStyle(
                  color: cs.onSurface,
                  fontWeight: context.tokens.weight.heavy,
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Full-width rows, newest first, each dated in full.
    final rows = _shown();
    final now = Clock.now();
    final thisWeek = rows.where((i) {
      final d = i.date;
      return now.difference(d).inDays < 7;
    }).length;

    final filterBar = _FilterBar(
      chips: [
        for (final kind in HistoryFilterKind.values)
          for (final value in _filter.of(kind))
            (
              key: '${kind.name}-$value',
              label: kind == HistoryFilterKind.person
                  ? copy.history.withPerson.replaceAll(
                      '{name}',
                      _label(kind, value),
                    )
                  : _label(kind, value),
              onRemove: () =>
                  setState(() => _filter = _filter.toggled(kind, value)),
            ),
      ],
      onFilter: _pickFilter,
    );

    if (rows.isEmpty) {
      return scaffold(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            filterBar,
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    copy.history.noneMatch,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: cs.onSurface,
                      fontWeight: context.tokens.weight.heavy,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return scaffold(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          filterBar,
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: rows.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return FlatSection(
                    child: Row(
                      children: [
                        HeadStat('${rows.length}', copy.history.workouts),
                        const SizedBox(width: 24),
                        HeadStat('$thisWeek', copy.history.thisWeek),
                      ],
                    ),
                  );
                }
                final item = rows[index - 1];
                return _HistoryCard(
                  item: item,
                  partners: [
                    for (final u
                        in _partners[item.workout.sessionId] ?? const <User>[])
                      u.name,
                  ],
                  unit: unit,
                  cs: cs,
                  onDiscarded: _load,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One filter that is on, as its chip: tapping it takes it off.
typedef _FilterChipData = ({String key, String label, VoidCallback onRemove});

/// The filters that are on, a chip each, then the button that picks them:
/// one row under the app bar, scrolling sideways.
class _FilterBar extends StatelessWidget {
  final List<_FilterChipData> chips;
  final VoidCallback onFilter;
  const _FilterBar({required this.chips, required this.onFilter});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
      child: Row(
        children: [
          for (final chip in chips)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Semantics(
                button: true,
                excludeSemantics: true,
                label: copy.history.removeFilter.replaceAll(
                  '{filter}',
                  chip.label,
                ),
                child: Material(
                  color: t.primary.withValues(alpha: 0.12),
                  shape: RoundedRectangleBorder(
                    borderRadius: t.brSm,
                    side: BorderSide(color: t.primary),
                  ),
                  child: InkWell(
                    key: ValueKey('history-chip-${chip.key}'),
                    borderRadius: t.brSm,
                    onTap: chip.onRemove,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            chip.label,
                            style: TextStyle(
                              fontSize: t.size.small,
                              fontWeight: t.weight.bold,
                              color: t.primary,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(AppIcons.close, size: 14, color: t.primary),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          TextButton.icon(
            key: const ValueKey('history-filter'),
            onPressed: onFilter,
            icon: const Icon(AppIcons.filter, size: 18),
            label: Text(copy.history.filter),
          ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final _HistoryItem item;
  final List<String> partners;
  final WeightUnit unit;
  final ColorScheme cs;

  /// The workout was thrown away from its summary: the list reloads.
  final VoidCallback onDiscarded;
  const _HistoryCard({
    required this.item,
    required this.partners,
    required this.unit,
    required this.cs,
    required this.onDiscarded,
  });

  @override
  Widget build(BuildContext context) {
    final date = item.date;
    // The workout's name; a freestyle one is its lifts.
    final title = item.workout.name.isNotEmpty
        ? item.workout.name
        : item.exercises.isNotEmpty
        ? item.exercises.map(exerciseName).join(' · ')
        : copy.history.untitled;

    final details = [
      _formatDuration(item.duration),
      if (item.volume > 0)
        '${_thousands(displayWeightFromPounds(item.volume, unit))} ${weightUnitSuffix(unit)}',
      if (item.workingSets > 0)
        copy.history.sets.replaceAll('{n}', '${item.workingSets}'),
      if (partners.isNotEmpty)
        copy.history.withPartners.replaceAll('{names}', _names(partners)),
    ].join(' · ');

    // A full-width row, split from the next by a hairline.
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () async {
          // A workout thrown away from its summary leaves the list.
          final discarded = await openPastWorkout(context, item.workout.id);
          if (discarded == true) onDiscarded();
        },
        child: Container(
          decoration: BoxDecoration(border: RowLines(context.tokens.hairline)),
          // The date and the name on one line, every figure of it in full
          // on the line under them.
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          numericDate(date),
                          style: context.tokens.mono(
                            TextStyle(
                              fontSize: context.tokens.size.small,
                              fontWeight: context.tokens.weight.bold,
                              color: cs.tertiary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: context.tokens.weight.heavy,
                              fontSize: context.tokens.size.bodyLg,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text.rich(
                      context.tokens.figuresIn(
                        details,
                        TextStyle(
                          fontSize: context.tokens.size.small,
                          fontWeight: context.tokens.weight.bold,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Icon(AppIcons.forward, color: cs.tertiary),
            ],
          ),
        ),
      ),
    );
  }

  String _thousands(double v) {
    final n = v.round();
    final s = n.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return buf.toString();
  }

  String _formatDuration(Duration d) =>
      d.inMinutes < 1 ? '<1m' : formatDurationShort(d.inSeconds);
}

String _names(List<String> names) {
  final clean = names.where((n) => n.isNotEmpty).toList();
  if (clean.isEmpty) return copy.history.friends;
  if (clean.length == 1) return clean[0];
  if (clean.length == 2) {
    return copy.history.twoNames
        .replaceAll('{a}', clean[0])
        .replaceAll('{b}', clean[1]);
  }
  return '${clean[0]}, ${clean[1]} +${clean.length - 2}';
}

class _HistoryItem {
  final Workout workout;
  final double volume;
  final int workingSets;
  final List<String> exercises;
  _HistoryItem({
    required this.workout,
    required this.volume,
    required this.workingSets,
    required this.exercises,
  });

  DateTime get date =>
      DateTime.fromMillisecondsSinceEpoch(workout.startedAtMs.toInt());
  Duration get duration =>
      Duration(milliseconds: (workout.endedAtMs - workout.startedAtMs).toInt());
}
