/// Finding an exercise among a thousand, for an account that counts by small
/// muscles: what they have done or made first, then everything, what most people do first, with
/// the variations of each folded under it. Words typed are looked up by the
/// core, as an assistant's are. The one page for adding and for swapping
/// (widgets/exercise_picker.dart opens it).
library;

import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../logic/exercises.dart';
import '../logic/muscles.dart';
import '../logic/say_error.dart';
import '../providers/workout_provider.dart';
import '../screens/muscles/exercise_editor.dart';
import '../services/app_logger.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/filter_chips.dart';
import 'common/flat.dart';
import 'dialogs/confirm_dialog.dart';
import 'exercise_info.dart';
import 'figure.dart';

/// Of the muscles [asked] for, the one [e] works most: the first asked for of
/// equal ones. Null when it works none.
MuscleShare? askedMuscle(CatalogExercise e, Iterable<String> asked) {
  final works = Amounts.from(e.trains);
  final most = works.most(asked);
  return most > 0
      ? MuscleShare(asked.firstWhere((m) => works[m] == most), most)
      : null;
}

/// What loads [e], then the groups it is for, most first: under its name. With
/// muscles [asked] for, the one of those it works most in the groups' place,
/// and how much.
String exerciseSub(CatalogExercise e, {Iterable<String> asked = const []}) => [
  equipmentOf(e.shownAs),
  switch (askedMuscle(e, asked)) {
    final found? =>
      copy.exercisePicker.works
          .replaceAll('{muscle}', Muscles.name(found.muscle))
          .replaceAll('{amount}', amountText(found.sets)),
    null => _worksFor(e),
  },
].where((said) => said.isNotEmpty).join(' · ');

/// The groups [e] is for, most first, or the muscle it works most.
String _worksFor(CatalogExercise e) {
  final groups = [
    for (final w in e.weights.where((w) => w.sets >= 0.5).take(3))
      Muscles.standardGroup(w.muscle)?.name ?? muscleName(w.muscle),
  ];
  return groups.isEmpty && e.trains.isNotEmpty
      ? Muscles.name(e.trains.first.muscle)
      : groups.join(', ');
}

/// The keys of what works the muscles [short] of sets, most of what is missing
/// first.
Future<List<String>> bestFor(
  BuildContext context,
  List<MuscleWeight> short,
) async {
  try {
    final found = await context.read<WorkoutProvider>().service.searchExercises(
      '',
      shortOf: short,
    );
    return found.keys;
  } catch (e) {
    AppLogger.instance.warn('Exercise', 'none found for muscles', error: e);
    return const [];
  }
}

/// Every exercise's key, the person's own and then what most people do first:
/// the order of [FindExercisesPage], read before it opens.
Future<List<String>> everydayFirst(BuildContext context) async {
  try {
    final all = await context.read<WorkoutProvider>().service.searchExercises(
      '',
    );
    return all.keys;
  } catch (e) {
    AppLogger.instance.warn('Exercise', 'no order to show them in', error: e);
    return const [];
  }
}

/// A row of the list.
sealed class _Row {
  const _Row();
}

class _Heading extends _Row {
  final String text;
  const _Heading(this.text);
}

class _One extends _Row {
  final CatalogExercise exercise;

  /// Under its base.
  final bool variation;
  final String? tag;

  /// Already in the workout: shown for what is under it, or because the
  /// words typed found it.
  final bool had;
  const _One(
    this.exercise, {
    this.variation = false,
    this.tag,
    this.had = false,
  });
}

/// "13 more ways", under their base.
class _More extends _Row {
  final String base;
  final int count;
  const _More(this.base, this.count);
}

/// A row that is what it is, whatever the list.
enum _Fixed { muscles, chips, make, showAll, nothing, nearest }

class _Is extends _Row {
  final _Fixed what;
  const _Is(this.what);
}

class FindExercisesPage extends StatefulWidget {
  /// The exercises in the workout: not offered.
  final Set<String> already;

  /// Given the picks; null when a tap picks one and closes the page.
  final void Function(List<String> picked)? onAdd;
  final String? title;

  /// Offered over the rest, each with why.
  final Map<String, String> first;

  /// Other ways to do the one being swapped, best first: offered next.
  final List<String> ways;

  /// Every exercise in the core's order, what most people do first
  /// ([everydayFirst]); A to Z for any it hasn't.
  final List<String> order;

  /// Only what works these, until they are put out: the muscles short of sets,
  /// and by how many.
  final List<MuscleWeight> shortOf;

  /// What works them, best first ([bestFor]), read before it opens.
  final List<String> best;

  /// Whether picking just one goes on to its sets and reps.
  final bool next;

  /// Whether a tap only shows an exercise's page: there is nothing to pick
  /// for.
  final bool looks;

  const FindExercisesPage({
    super.key,
    required this.already,
    this.onAdd,
    this.title,
    this.first = const {},
    this.ways = const [],
    this.order = const [],
    this.shortOf = const [],
    this.best = const [],
    this.next = false,
    this.looks = false,
  });

  @override
  State<FindExercisesPage> createState() => _FindExercisesPageState();
}

class _FindExercisesPageState extends State<FindExercisesPage> {
  final _search = TextEditingController();
  final _scroll = ScrollController();

  /// In the order tapped.
  final _picked = <String>{};
  BodyPart? _part;
  EquipmentKind? _equipment;
  late final _muscles = {for (final m in widget.shortOf) m.muscle};

  /// Bases whose variations are shown.
  final _open = <String>{};
  bool _allYours = false;

  /// What the words last typed found, by key; and what went wrong instead.
  late List<String> _found = widget.best;

  /// Nothing has every word: these have the most of them.
  bool _near = false;
  String? _error;

  /// Which search is the latest: an answer to an earlier one is dropped.
  int _asked = 0;

  /// Everything in the page's order, and each base's variations so.
  late List<CatalogExercise> _all;
  late Map<String, List<CatalogExercise>> _variations;
  List<_Row> _rows = const [];

  String get _words => _search.text.trim();

  @override
  void initState() {
    super.initState();
    _read();
    _rows = _muscles.isEmpty ? _browse() : _bestRows();
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _read() {
    final places = {for (final (i, key) in widget.order.indexed) key: i};
    // The person's own are under Yours, right above: here they come last.
    int placeOf(CatalogExercise e) =>
        e.builtin ? places[e.key] ?? places.length : places.length + 1;
    final named =
        [
          for (final e in ExerciseCatalog.all)
            (placeOf(e), e.name.toLowerCase(), e),
        ]..sort((a, b) {
          final place = a.$1.compareTo(b.$1);
          return place != 0 ? place : a.$2.compareTo(b.$2);
        });
    _all = [for (final (_, _, e) in named) e];
    final keys = {for (final e in _all) e.key};
    _variations = {};
    for (final e in _all) {
      if (keys.contains(e.variationOf)) {
        (_variations[e.variationOf] ??= []).add(e);
      }
    }
  }

  bool get _filtering =>
      _part != null || _equipment != null || _muscles.isNotEmpty;

  bool _matches(CatalogExercise e) =>
      (_equipment == null || e.shownAs == _equipment) &&
      (_part == null || e.bodyParts.contains(_part)) &&
      _worksThem(e);

  bool _worksThem(CatalogExercise e) =>
      _muscles.isEmpty ||
      e.trains.any((w) => w.sets >= 0.5 && _muscles.contains(w.muscle));

  bool _offered(CatalogExercise e) =>
      !widget.already.contains(e.key) && _matches(e);

  /// The list with nothing typed.
  List<_Row> _browse() {
    final c = copy.exercisePicker;
    final first = _firstRows();
    // None is there twice.
    final said = {
      for (final row in first)
        if (row is _One) row.exercise.key,
    };
    final yours = _yours().where((e) => !said.contains(e.key)).toList();
    final shown = _allYours ? yours : yours.take(8).toList();
    said.addAll([for (final e in shown) e.key]);
    final everything = _everything(said);
    return [
      if (widget.shortOf.isNotEmpty) const _Is(_Fixed.muscles),
      const _Is(_Fixed.chips),
      const _Is(_Fixed.make),
      ...first,
      if (yours.isNotEmpty) ...[
        _Heading(c.yours),
        for (final e in shown) ...[_One(e), ..._under(e, said)],
        if (!_allYours && yours.length > 8) const _Is(_Fixed.showAll),
      ],
      if (everything.isNotEmpty) ...[_Heading(c.everything), ...everything],
      if (first.isEmpty && yours.isEmpty && everything.isEmpty)
        const _Is(_Fixed.nothing),
    ];
  }

  /// Easier and harder, then other ways to do it: the plainest for each other
  /// kind of equipment, which is what a taken machine or an empty rack asks
  /// for, then the rest, of which what they have done comes first.
  List<_Row> _firstRows() {
    final ways = [
      for (final (i, key) in widget.ways.indexed)
        if (!widget.first.containsKey(key))
          if (ExerciseCatalog.of(key) case final e? when _offered(e))
            (i < 5, e),
    ];
    final ranked = [
      for (final (first, e) in ways)
        if (first) e,
      for (final (first, e) in ways)
        if (!first && e.lastDoneMs > 0) e,
      for (final (first, e) in ways)
        if (!first && e.lastDoneMs == 0) e,
    ];
    return [
      for (final MapEntry(:key, :value) in widget.first.entries)
        if (ExerciseCatalog.of(key) case final e? when _offered(e))
          _One(e, tag: value),
      if (ranked.isNotEmpty) _Heading(copy.exercisePicker.sameIdea),
      for (final e in ranked.take(5)) _One(e),
    ];
  }

  /// Their own never done, then what they have done, last done first.
  List<CatalogExercise> _yours() {
    final yours = [
      for (final e in _all)
        if ((!e.builtin || e.lastDoneMs > 0) && _offered(e)) e,
    ];
    final own = yours.where((e) => e.lastDoneMs == 0).toList();
    final done = yours.where((e) => e.lastDoneMs > 0).toList()
      ..sort((a, b) => b.lastDoneMs.compareTo(a.lastDoneMs));
    return [...own, ...done];
  }

  /// Each base with its variations folded under it; a variation that
  /// matches where its base doesn't is a row of its own.
  List<_Row> _everything(Set<String> said) {
    final rows = <_Row>[];
    for (final e in _all) {
      final base = _variations.containsKey(e.key);
      if (!base) {
        final under = ExerciseCatalog.of(e.variationOf);
        final folded =
            under != null &&
            _variations.containsKey(under.key) &&
            _matches(under);
        if (!folded && _offered(e) && !said.contains(e.key)) {
          rows.add(_One(e));
        }
        continue;
      }
      if (!_matches(e)) continue;
      if (said.contains(e.key)) continue;
      final under = _under(e, said);
      final had = widget.already.contains(e.key);
      if (had && under.isEmpty) continue;
      rows
        ..add(_One(e, had: had))
        ..addAll(under);
    }
    return rows;
  }

  /// "11 more ways", and those once it is open, but for any [said] elsewhere;
  /// nothing under one with none.
  List<_Row> _under(CatalogExercise e, Set<String> said) {
    final under = [
      for (final v in _variations[e.key] ?? const <CatalogExercise>[])
        if (_offered(v) && !said.contains(v.key)) v,
    ];
    return [
      if (under.isNotEmpty) _More(e.key, under.length),
      if (_open.contains(e.key))
        for (final v in under) _One(v, variation: true),
    ];
  }

  /// What works the muscles asked for, best first, each on a row of its own.
  List<_Row> _bestRows() {
    final found = [
      for (final key in _found)
        if (ExerciseCatalog.of(key) case final e? when _offered(e)) e,
    ];
    return [
      const _Is(_Fixed.muscles),
      const _Is(_Fixed.chips),
      const _Is(_Fixed.make),
      if (found.isEmpty)
        const _Is(_Fixed.nothing)
      else
        _Heading(copy.exercisePicker.bestFirst),
      for (final e in found) _One(e),
    ];
  }

  /// The list for the words typed: what they found, best first, and last
  /// one of that name to make.
  List<_Row> _results() {
    final asked = _words.toLowerCase();
    final found = [
      for (final key in _found)
        if (ExerciseCatalog.of(key) case final e? when _worksThem(e)) e,
    ];
    bool named(CatalogExercise e) => e.name.toLowerCase() == asked;
    return [
      if (widget.shortOf.isNotEmpty) const _Is(_Fixed.muscles),
      // What still narrows them.
      if (_equipment != null) const _Is(_Fixed.chips),
      if (_near && found.isNotEmpty) const _Is(_Fixed.nearest),
      for (final e in found) _One(e, had: widget.already.contains(e.key)),
      if (found.isEmpty) const _Is(_Fixed.nothing),
      if (!found.any(named)) const _Is(_Fixed.make),
    ];
  }

  /// The list again after anything that decides it: at once, or once the
  /// core has looked the words up.
  Future<void> _narrow() async {
    final asked = ++_asked;
    if (_words.isEmpty && _muscles.isEmpty) {
      setState(() {
        _error = null;
        _rows = _browse();
      });
      return;
    }
    // The cross to empty the field.
    setState(() {});
    var found = const <String>[];
    var near = false;
    String? error;
    try {
      final said = await context
          .read<WorkoutProvider>()
          .service
          .searchExercises(
            _words,
            equipment: _equipment,
            region: _part == null ? null : regionOf(_part!),
            shortOf: [
              for (final m in widget.shortOf)
                if (_muscles.contains(m.muscle)) m,
            ],
          );
      found = said.keys;
      near = said.near;
    } catch (e) {
      error = sayError(e);
    }
    if (!mounted || asked != _asked) return;
    setState(() {
      _found = found;
      _near = near;
      _error = error;
      _rows = _words.isEmpty ? _bestRows() : _results();
    });
    _toTop();
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _filter(VoidCallback change) {
    change();
    unawaited(_narrow());
    _toTop();
  }

  void _pick(String key) {
    if (widget.looks) return unawaited(_look(key));
    if (widget.onAdd == null) return Navigator.pop(context, key);
    setState(() {
      if (!_picked.remove(key)) _picked.add(key);
    });
  }

  void _add() {
    final picked = List.of(_picked);
    Navigator.pop(context);
    widget.onAdd?.call(picked);
  }

  /// Back with exercises picked: asks first, and staying is what stands out.
  Future<void> _askToLeave() async {
    _putKeyboardAway();
    final c = copy.exercisePicker;
    final discard = await confirmDialog(
      context,
      title: c.discardTitle,
      body: c.discardBody,
      confirm: c.discardConfirm,
      cancel: c.discardCancel,
      gentle: true,
    );
    if (discard && mounted) Navigator.pop(context);
  }

  /// The search would have its keyboard up again once the page about to open
  /// is closed.
  static void _putKeyboardAway() =>
      FocusManager.instance.primaryFocus?.unfocus();

  /// One of their own, called what was typed, made in the editor and picked.
  Future<void> _make() async {
    _putKeyboardAway();
    final key = await openExerciseEditor(context, name: _words);
    if (key == null || !mounted) return;
    if (widget.onAdd == null && !widget.looks) {
      return Navigator.pop(context, key);
    }
    _read();
    if (!widget.looks && !widget.already.contains(key)) _picked.add(key);
    _search.clear();
    await _narrow();
  }

  /// Its page, where it can be changed or taken away.
  Future<void> _look(String key) async {
    _putKeyboardAway();
    final c = copy.exercisePicker;
    final chosen = await showExerciseInfo(
      context,
      key,
      offer: widget.looks
          ? null
          : (
              can: (key) =>
                  !widget.already.contains(key) && !_picked.contains(key),
              label: widget.onAdd == null ? c.swap : c.pick,
            ),
      asked: _muscles,
    );
    if (!mounted) return;
    if (chosen != null) {
      if (widget.onAdd == null) return Navigator.pop(context, chosen);
      final only = _picked.isEmpty;
      _picked.add(chosen);
      // The only one: straight to its sets and reps.
      if (only && widget.next) return _add();
      // Its tick would be out of sight in a folded family.
      final base = ExerciseCatalog.of(chosen)?.variationOf ?? '';
      if (base.isNotEmpty) _open.add(base);
    }
    _read();
    _picked.removeWhere((key) => !_all.any((e) => e.key == key));
    await _narrow();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.exercisePicker;
    // Where all that narrows the list would leave no room for it, it scrolls
    // away with it: a small phone with the workout's bar, or large text.
    final scrolls =
        largeText(context) ||
        MediaQuery.sizeOf(context).height -
                MediaQuery.viewPaddingOf(context).bottom <
            600;
    final parts = FlatScrollTabs(
      labels: [
        c.all,
        for (final part in BodyPart.values) bodyPartLabels[part]!,
      ],
      colors: [for (var i = 0; i <= BodyPart.values.length; i++) t.text],
      selected: _part == null ? 0 : _part!.index + 1,
      onSelect: (i) => _filter(
        () => _part = i == null || i == 0 ? null : BodyPart.values[i - 1],
      ),
      toggles: true,
    );
    return PopScope(
      canPop: _picked.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_askToLeave());
      },
      child: Scaffold(
        appBar: AppBar(title: PageTitle(widget.title ?? c.title)),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(border: RowLines(t.hairline)),
              child: TextField(
                controller: _search,
                onChanged: (_) => unawaited(_narrow()),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: c.searchAny,
                  hintStyle: TextStyle(color: t.muted),
                  prefixIcon: const Icon(AppIcons.search, size: 20),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: c.clear,
                          icon: const Icon(AppIcons.close, size: 18),
                          onPressed: () => _filter(_search.clear),
                        ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            if (!scrolls) parts,
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.only(
                  bottom:
                      24 +
                      (_picked.isEmpty
                          ? MediaQuery.paddingOf(context).bottom
                          : 0),
                ),
                itemCount: _rows.length + (scrolls ? 1 : 0),
                itemBuilder: (context, i) => scrolls
                    ? (i == 0 ? parts : _row(_rows[i - 1]))
                    : _row(_rows[i]),
              ),
            ),
            if (_picked.isNotEmpty)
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
                  child: FilledButton(
                    onPressed: _add,
                    child: Text(switch (_picked.length) {
                      1 => widget.next ? c.nextOne : c.addOne,
                      final n => c.addMany.replaceAll('{n}', '$n'),
                    }),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _row(_Row row) {
    final c = copy.exercisePicker;
    return switch (row) {
      _Heading(:final text) => FlatHeading(text),
      _One(:final exercise) => _ExerciseRow(
        row: row,
        one: widget.onAdd == null,
        asked: _muscles,
        selected: _picked.contains(exercise.key),
        onTap: row.had && !widget.looks ? null : () => _pick(exercise.key),
        onLook: () => _look(exercise.key),
      ),
      _More(:final base, :final count) => _MoreRow(
        count: count,
        open: _open.contains(base),
        onTap: () => setState(() {
          _open.remove(base) ? null : _open.add(base);
          _rows = _browse();
        }),
      ),
      _Is(what: _Fixed.muscles) => FilterChips(
        below: 0,
        children: [
          for (final MuscleWeight(muscle: m) in widget.shortOf)
            FilterChipBox(
              key: ValueKey('picker-muscle-$m'),
              label: Muscles.name(m),
              on: _muscles.contains(m),
              onTap: () =>
                  _filter(() => _muscles.remove(m) ? null : _muscles.add(m)),
            ),
        ],
      ),
      _Is(what: _Fixed.chips) => FilterChips(
        below: 10,
        children: equipmentChips(
          chosen: _equipment,
          onTap: (kind) =>
              _filter(() => _equipment = _equipment == kind ? null : kind),
          keyPrefix: 'picker-filter',
        ),
      ),
      _Is(what: _Fixed.make) => FlatRow(
        key: const Key('picker-new-exercise'),
        icon: AppIcons.add,
        label: _words.isEmpty
            ? copy.exerciseEditor.newButton
            : c.make.replaceAll('{name}', _words),
        onTap: _make,
      ),
      _Is(what: _Fixed.showAll) => FlatRow(
        label: c.showAll,
        chevron: false,
        onTap: () => setState(() {
          _allYours = true;
          _rows = _browse();
        }),
      ),
      _Is(what: _Fixed.nearest) => Padding(
        padding: const EdgeInsets.fromLTRB(
          FlatSection.margin,
          14,
          FlatSection.margin,
          6,
        ),
        child: Text(c.nearest, style: TextStyle(color: context.tokens.muted)),
      ),
      _Is(what: _Fixed.nothing) => _nothing(),
    };
  }

  Widget _nothing() {
    final t = context.tokens;
    final c = copy.exercisePicker;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          Text(
            _error ?? (_filtering ? c.nothingFiltered : c.nothingCalled),
            textAlign: TextAlign.center,
            style: TextStyle(color: t.muted),
          ),
          if (_filtering && _error == null)
            TextButton(
              onPressed: () => _filter(() {
                _part = null;
                _equipment = null;
                _muscles.clear();
              }),
              child: Text(c.clear),
            ),
        ],
      ),
    );
  }
}

/// Opens or folds the variations of the exercise over it.
class _MoreRow extends StatelessWidget {
  final int count;
  final bool open;
  final VoidCallback onTap;

  const _MoreRow({
    required this.count,
    required this.open,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.exercisePicker;
    return Semantics(
      expanded: open,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: FlatSection.margin),
            decoration: BoxDecoration(border: RowLines(t.hairline)),
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    count == 1
                        ? c.moreWaysOne
                        : c.moreWays.replaceAll('{n}', '$count'),
                    style: TextStyle(
                      fontSize: t.size.small,
                      fontWeight: t.weight.bold,
                      color: t.muted,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Icon(
                  open ? AppIcons.expandUp : AppIcons.expandDown,
                  size: 18,
                  color: t.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  final _One row;

  /// A tap picks it and closes the page: no tick box.
  final bool one;

  /// The muscles asked for: it says how much it works one of them.
  final Set<String> asked;
  final bool selected;

  /// Null for one that can't be picked.
  final VoidCallback? onTap;
  final VoidCallback onLook;

  const _ExerciseRow({
    required this.row,
    required this.one,
    required this.asked,
    required this.selected,
    required this.onTap,
    required this.onLook,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.exercisePicker;
    final e = row.exercise;
    final sub = row.had ? c.inWorkout : exerciseSub(e, asked: asked);
    return Semantics(
      // What the tick box says to the eye.
      checked: one || row.had ? null : selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.fromLTRB(
              FlatSection.margin + (row.variation ? 16 : 0),
              8,
              FlatSection.margin,
              8,
            ),
            decoration: BoxDecoration(border: RowLines(t.hairline)),
            constraints: const BoxConstraints(minHeight: 56 + 16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.name,
                        style: TextStyle(
                          fontSize: t.size.bodyLg,
                          fontWeight: t.weight.bold,
                          color: row.had ? t.muted : t.text,
                        ),
                      ),
                      if (sub.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          sub,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: t.size.small,
                            color: t.muted,
                          ),
                        ),
                      ],
                      if (row.tag case final tag?) ...[
                        const SizedBox(height: 5),
                        ExerciseTag(tag),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                // Its page too, which the button beside it says aloud.
                GestureDetector(
                  key: Key('look-${e.key}'),
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: onLook,
                  child: ExercisePicture(exercise: e),
                ),
                IconButton(
                  key: Key('info-${e.key}'),
                  tooltip: '${copy.liftInfo.open}, ${e.name}',
                  onPressed: onLook,
                  icon: Icon(AppIcons.info, size: t.size.title, color: t.muted),
                ),
                SizedBox.square(
                  dimension: t.size.title,
                  child: row.had
                      ? null
                      : Icon(
                          one
                              ? AppIcons.forward
                              : selected
                              ? AppIcons.boxTicked
                              : AppIcons.box,
                          size: t.size.title,
                          color: selected ? t.primary : t.muted,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An exercise at the hardest point of its rep, small; [onTap] shows its
/// page. Left empty while the list flies past.
class ExercisePicture extends StatefulWidget {
  final CatalogExercise exercise;
  final VoidCallback? onTap;

  const ExercisePicture({super.key, required this.exercise, this.onTap});

  @override
  State<ExercisePicture> createState() => _ExercisePictureState();
}

class _ExercisePictureState extends State<ExercisePicture> {
  bool _shown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shown) return;
    _shown = !Scrollable.recommendDeferredLoadingForContext(context);
    if (!_shown) _wait();
  }

  /// Looks again each frame until the list has slowed.
  void _wait() => SchedulerBinding.instance.scheduleFrameCallback((_) {
    if (!mounted || _shown) return;
    if (Scrollable.recommendDeferredLoadingForContext(context)) return _wait();
    setState(() => _shown = true);
  });

  @override
  Widget build(BuildContext context) {
    final e = widget.exercise;
    final shares = {for (final w in e.trains) w.muscle: w.sets};
    final t = context.tokens;
    final picture = FigureOr(
      figure: (failed) => SizedBox.square(
        dimension: 56,
        child: _shown
            ? StillFigure(
                exercise: e.key,
                shares: shares,
                side: seenFromBehind(shares)
                    ? FigureSide.back
                    : FigureSide.front,
                onFailed: failed,
              )
            : null,
      ),
      // Still the way to its page, where it is one.
      instead: widget.onTap == null
          ? const SizedBox.shrink()
          : SizedBox.square(
              dimension: 56,
              child: Icon(AppIcons.info, size: t.size.title, color: t.muted),
            ),
    );
    if (widget.onTap == null) return ExcludeSemantics(child: picture);
    return Semantics(
      button: true,
      label: '${copy.liftInfo.open}, ${e.name}',
      child: GestureDetector(
        key: Key('look-${e.key}'),
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: picture,
      ),
    );
  }
}

/// Why an exercise is offered first, or a body part it trains: a plain pill,
/// one colour for all.
class ExerciseTag extends StatelessWidget {
  final String text;

  const ExerciseTag(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        borderRadius: t.brSm,
        border: Border.all(color: t.hairline),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: t.size.caption,
          fontWeight: t.weight.bold,
          color: t.muted,
        ),
      ),
    );
  }
}
