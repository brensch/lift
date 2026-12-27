import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../services/app_logger.dart';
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
import '../theme/theme_spec.dart';
import '../theme/app_icons.dart';
import 'completed_workout_screen.dart';
import 'history_filter_screen.dart';
import 'open_loaded.dart';
import '../logic/clock.dart';

/// What History opens with: the finished workouts, newest first, and who
/// each group session among them was with, as this phone keeps it.
class HistoryLoaded {
  final List<WorkoutWithSummary> workouts;
  final List<SessionRoster> rosters;

  /// People the filter may be on whom no roster has yet: the names of
  /// their chips.
  final List<User> people;
  const HistoryLoaded(this.workouts, this.rosters, {this.people = const []});

  /// Both, from the core.
  static Future<HistoryLoaded> read(
    WorkoutServiceWrapper service, {
    List<User> people = const [],
  }) async {
    final workouts = await service.listWorkoutSummaries();
    final sessions = _sessionIds(workouts.map((w) => w.workout));
    return HistoryLoaded(
      workouts,
      sessions.isEmpty ? const [] : await service.keptSessionRosters(sessions),
      people: people,
    );
  }
}

Set<String> _sessionIds(Iterable<Workout> workouts) => {
  for (final w in workouts)
    if (w.sessionId.isNotEmpty) w.sessionId,
};

/// Open History loaded ([openLoaded]), showing the workouts [filter]
/// lets through; its filters can be changed there, and Back comes back.
/// [people] are who [filter] is on, for their names.
Future<void> openHistory(
  BuildContext context, {
  HistoryFilter filter = HistoryFilter.none,
  List<User> people = const [],
}) {
  final service = context.read<WorkoutServiceWrapper>();
  return openLoaded(
    context,
    Uri(
      path: '/history',
      queryParameters: filter.isEmpty ? null : filter.query,
    ).toString(),
    () => HistoryLoaded.read(service, people: people),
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

  /// Everyone trained with, by user id, as the newest workout with them
  /// has them.
  Map<String, User> _people = const {};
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
      AppLogger.instance.warn('History', 'not read', error: e);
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
    final people = <String, User>{};
    for (final u in widget.loaded?.people ?? const <User>[]) {
      people[u.id] = u;
    }
    for (final item in _items ?? const <_HistoryItem>[]) {
      for (final u in _partners[item.workout.sessionId] ?? const <User>[]) {
        if (u.name.isNotEmpty) people.putIfAbsent(u.id, () => u);
      }
    }
    _people = people;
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

  /// The items [filter] lets through, newest first.
  List<_HistoryItem> _shown([HistoryFilter? filter]) => [
    for (final item in _items ?? const <_HistoryItem>[])
      if ((filter ?? _filter).matches(
        template: item.workout.templateId,
        people: _peopleIn(item),
        lifts: item.exercises.toSet(),
      ))
        item,
  ];

  Set<String> _peopleIn(_HistoryItem item) => {
    for (final u in _partners[item.workout.sessionId] ?? const <User>[]) u.id,
  };

  /// What can be filtered on: everyone trained with, each workout started
  /// from (named as its newest one is) and every lift done, each with how
  /// many workouts have it, most first; and whatever the filter is on.
  List<HistoryFilterOption> _options() {
    final items = _items ?? const <_HistoryItem>[];
    final counts = {
      for (final kind in HistoryFilterKind.values) kind: <String, int>{},
    };
    final workoutNames = <String, String>{};
    void add(HistoryFilterKind kind, String value) =>
        counts[kind]![value] = (counts[kind]![value] ?? 0) + 1;
    for (final i in items) {
      for (final id in _peopleIn(i)) {
        add(HistoryFilterKind.person, id);
      }
      final template = i.workout.templateId;
      if (template.isNotEmpty) {
        add(HistoryFilterKind.workout, template);
        workoutNames.putIfAbsent(template, () => i.workout.name);
      }
      for (final lift in i.exercises.toSet()) {
        add(HistoryFilterKind.lift, lift);
      }
    }
    String label(HistoryFilterKind kind, String value) => switch (kind) {
      HistoryFilterKind.person => _people[value]?.name ?? copy.history.someone,
      HistoryFilterKind.workout => workoutNames[value] ?? copy.history.untitled,
      HistoryFilterKind.lift => exerciseName(value),
    };
    return [
      for (final kind in HistoryFilterKind.values)
        ...([
          for (final value in {...counts[kind]!.keys, ..._filter.of(kind)})
            HistoryFilterOption(
              kind: kind,
              value: value,
              label: label(kind, value),
              count: counts[kind]![value] ?? 0,
              person: kind == HistoryFilterKind.person ? _people[value] : null,
            ),
        ]..sort(
          (a, b) => a.count != b.count
              ? b.count.compareTo(a.count)
              : a.label.toLowerCase().compareTo(b.label.toLowerCase()),
        )),
    ];
  }

  Future<void> _pickFilter(List<HistoryFilterOption> options) async {
    final picked = await openHistoryFilter(
      context,
      filter: _filter,
      options: options,
      count: (f) => _shown(f).length,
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

    final options = _options();
    final head = _HistoryHead(
      workouts: rows.length,
      thisWeek: thisWeek,
      on: [
        for (final o in options)
          if (_filter.has(o.kind, o.value)) o,
      ],
      onFilter: () => _pickFilter(options),
      onRemove: (o) =>
          setState(() => _filter = _filter.toggled(o.kind, o.value)),
    );

    if (rows.isEmpty) {
      return scaffold(
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            head,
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
          head,
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.only(bottom: 24),
              itemCount: rows.length,
              itemBuilder: (context, index) {
                final item = rows[index];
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

/// History's head: how many workouts are shown and how many this week,
/// the filter button beside them, and under them each filter that is on
/// as a chip that takes it off.
class _HistoryHead extends StatelessWidget {
  final int workouts;
  final int thisWeek;
  final List<HistoryFilterOption> on;
  final VoidCallback onFilter;
  final ValueChanged<HistoryFilterOption> onRemove;

  const _HistoryHead({
    required this.workouts,
    required this.thisWeek,
    required this.on,
    required this.onFilter,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return FlatSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              HeadStat('$workouts', copy.history.workouts),
              const SizedBox(width: 24),
              HeadStat('$thisWeek', copy.history.thisWeek),
              const Spacer(),
              IconButton(
                key: const ValueKey('history-filter'),
                tooltip: copy.history.filter,
                onPressed: onFilter,
                isSelected: on.isNotEmpty,
                style: IconButton.styleFrom(
                  backgroundColor: on.isEmpty
                      ? null
                      : cs.primary.withValues(alpha: 0.12),
                ),
                icon: Icon(
                  AppIcons.filter,
                  color: on.isEmpty ? cs.onSurface : cs.primary,
                ),
              ),
            ],
          ),
          if (on.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final o in on)
                  HistoryFilterChip(
                    key: ValueKey('history-chip-${o.kind.name}-${o.value}'),
                    option: o,
                    selected: true,
                    onTap: () => onRemove(o),
                  ),
              ],
            ),
          ],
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
