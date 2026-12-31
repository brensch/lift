/// Ticking muscles from one list of groups: what an exercise works, each at
/// how much of a set, or what is in a group. A group's row is read back from
/// its muscles, which are all that is kept; its arrow opens them, to set one
/// by one. The figure over it colours on every tap.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../logic/exercises.dart';
import '../logic/muscles.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/choice.dart';
import 'common/flat.dart';
import 'figure.dart';

/// Tick what an exercise works, on a page of its own: [amounts] is changed
/// as it is ticked, and [onChanged] told, so the page underneath keeps it.
Future<void> tickWorks(
  BuildContext context, {
  required Amounts amounts,
  required VoidCallback onChanged,
  String? note,
}) => pushPage<void>(
  context,
  name: 'page/what-it-works',
  page: (_) => FlatPage(
    title: copy.exerciseEditor.worksHeading,
    scrolls: false,
    child: MuscleTicks(
      amounts: amounts,
      onChanged: onChanged,
      hint: copy.exerciseEditor.worksHint,
      note: note,
      groups: [
        for (final g in Muscles.standard)
          (
            id: g.id,
            name: g.name,
            muscles: g.muscles,
            main: g.main.isEmpty ? g.muscles : g.main,
          ),
      ],
    ),
  ),
);

/// Tick what is in a group, on a page of its own: by the app's own groups,
/// so "Push" is three taps.
Future<void> tickMembers(
  BuildContext context, {
  required Amounts amounts,
  required VoidCallback onChanged,
}) => pushPage<void>(
  context,
  name: 'page/whats-in-it',
  page: (_) => FlatPage(
    title: copy.muscleGroups.membersTitle,
    scrolls: false,
    child: MuscleTicks(
      amounts: amounts,
      onChanged: onChanged,
      hint: copy.muscleGroups.membersHint,
      shares: false,
      groups: [
        for (final g in Muscles.standard)
          (id: g.id, name: g.name, muscles: g.muscles, main: g.muscles),
      ],
    ),
  ),
);

class MuscleTicks extends StatefulWidget {
  final Amounts amounts;
  final VoidCallback onChanged;
  final List<TickGroup> groups;
  final String hint;

  /// More to know, under the hint.
  final String? note;

  /// Whether each has an amount; else in or not.
  final bool shares;

  const MuscleTicks({
    super.key,
    required this.amounts,
    required this.onChanged,
    required this.groups,
    required this.hint,
    this.note,
    this.shares = true,
  });

  @override
  State<MuscleTicks> createState() => _MuscleTicksState();
}

/// The group that is no group: every muscle in none of the others.
const _other = '';

class _MuscleTicksState extends State<MuscleTicks> {
  final _open = <String>{};

  /// The muscle ticked last on its own: the figure comes in on a small one.
  String? _near;

  late final List<String> _outside = () {
    final held = {for (final g in widget.groups) ...g.muscles};
    return [
      for (final m in Muscles.all)
        if (!held.contains(m.id)) m.id,
    ];
  }();

  void _change(VoidCallback change) {
    setState(change);
    widget.onChanged();
  }

  void _set(String id, double sets) => _change(() {
    widget.amounts.set(id, sets);
    _near = sets > 0 ? id : null;
  });

  void _toggle(TickGroup g) => _change(() {
    _near = null;
    final now = widget.amounts;
    if (widget.shares) return now.toggle(g);
    // In a group: some of it becomes all of it before it goes.
    final all = g.muscles.every((m) => now[m] > 0);
    now.setAll(g.muscles, all ? 0 : 1);
  });

  void _openOrClose(String id) =>
      setState(() => _open.remove(id) ? null : _open.add(id));

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    // Where it can't be drawn the rows say all of it.
    final figure = FigureOr(
      figure: (failed) => SizedBox(
        height: figureHeight(context, 0.28),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: BothSides(
                shares: Map.of(widget.amounts.of),
                near: _near,
                onFailed: failed,
              ),
            ),
          ),
        ),
      ),
    );
    final hint = TextStyle(fontSize: t.size.small, color: t.muted);
    final hints = Padding(
      padding: const EdgeInsets.fromLTRB(
        FlatSection.margin,
        4,
        FlatSection.margin,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Text(widget.hint, style: hint),
          if (widget.note case final note?) Text(note, style: hint),
        ],
      ),
    );
    final rows = [
      for (final g in widget.groups) ..._group(g),
      if (_outside.isNotEmpty) ...[
        _Row(
          name: copy.muscleTicks.other,
          open: _open.contains(_other),
          onOpen: () => _openOrClose(_other),
          onTap: () => _openOrClose(_other),
        ),
        if (_open.contains(_other)) ..._outside.map(_muscle),
      ],
    ];
    final pinned = pinsFigure(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (pinned) ...[
          figure,
          DecoratedBox(
            decoration: BoxDecoration(border: RowLines(t.hairline)),
            child: hints,
          ),
        ],
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (!pinned) ...[figure, hints],
              ...rows,
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _group(TickGroup g) {
    final now = widget.amounts;
    final state = widget.shares
        ? now.state(g)
        : g.muscles.every((m) => now[m] > 0)
        ? TickState.on
        : g.muscles.any((m) => now[m] > 0)
        ? TickState.mixed
        : TickState.off;
    final open = _open.contains(g.id);
    return [
      _Row(
        key: Key('tick-${g.id}'),
        name: g.name,
        state: state,
        open: open,
        onOpen: () => _openOrClose(g.id),
        onTap: () => _toggle(g),
        under: !widget.shares || state == TickState.off
            ? null
            : _amounts(g, now.same(g)),
      ),
      if (open) ...g.muscles.map(_muscle),
    ];
  }

  /// How much of a set the group is worked, under its name.
  Widget _amounts(TickGroup g, double? sets) {
    final t = context.tokens;
    final amount = sets == null ? null : Amount.of(sets);
    final beside = TextStyle(fontSize: t.size.small, color: t.muted);
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: ChoiceToggle<Amount>(
            selected: amount,
            options: [
              for (final a in [Amount.main, Amount.helps, Amount.bit])
                (a, a.label, ''),
            ],
            onPicked: (a) => _change(() => widget.amounts.setGroup(g, a.sets)),
          ),
        ),
        if (sets == null)
          Text(copy.muscleTicks.mixed, style: beside)
        else if (amount == null)
          Text(shareText(sets), style: t.mono(beside)),
      ],
    );
  }

  Widget _muscle(String id) {
    final m = Muscles.of(id);
    final now = widget.amounts[id];
    final name = Muscles.name(id);
    final anatomical = m?.anatomicalName ?? '';
    final sub = [
      if (anatomical.toLowerCase() != name.toLowerCase()) anatomical,
      if (m?.deep ?? false) copy.muscleTicks.deep,
    ].where((s) => s.isNotEmpty).join(' · ');
    if (!widget.shares) {
      return _MuscleRow(
        key: Key('muscle-$id'),
        name: name,
        sub: sub,
        ticked: now > 0,
        onTap: () => _set(id, now > 0 ? 0 : 1),
      );
    }
    final amount = Amount.of(now);
    return Choice<Amount>(
      title: name,
      selected: amount,
      options: [for (final a in Amount.values) (a, a.label, a.sub)],
      // At the line's end, under the amount.
      valueStart: MediaQuery.sizeOf(context).width,
      onPicked: (a) => _set(id, a.sets),
      row: (_, open) => _MuscleRow(
        key: Key('muscle-$id'),
        name: name,
        sub: sub,
        value: amountText(now),
        quiet: now == 0,
        onTap: open!,
      ),
    );
  }
}

/// A group: a tick, its name, what is [under] it, and an arrow that shows
/// its muscles.
class _Row extends StatelessWidget {
  final String name;

  /// Null for a row with nothing to tick.
  final TickState? state;
  final bool open;
  final VoidCallback onOpen;
  final VoidCallback onTap;
  final Widget? under;

  const _Row({
    super.key,
    required this.name,
    this.state,
    required this.open,
    required this.onOpen,
    required this.onTap,
    this.under,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final c = copy.muscleTicks;
    final (icon, colour) = switch (state) {
      TickState.on => (AppIcons.checkCircle, t.primary),
      TickState.mixed => (AppIcons.removeCircle, t.primary),
      TickState.off || null => (AppIcons.circle, t.muted),
    };
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          padding: const EdgeInsets.only(left: FlatSection.margin, right: 4),
          child: Row(
            children: [
              if (state != null) ...[
                Icon(icon, size: t.size.titleLg, color: colour),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 8,
                    children: [
                      Semantics(
                        checked: switch (state) {
                          TickState.on => true,
                          TickState.off => false,
                          _ => null,
                        },
                        mixed: state == TickState.mixed ? true : null,
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: t.size.bodyLg,
                            fontWeight: t.weight.bold,
                            color: t.text,
                          ),
                        ),
                      ),
                      ?under,
                    ],
                  ),
                ),
              ),
              SizedBox(
                width: 48,
                height: 48,
                child: IconButton(
                  tooltip: (open ? c.close : c.open).replaceAll('{name}', name),
                  onPressed: onOpen,
                  icon: Icon(
                    open ? AppIcons.expandUp : AppIcons.expandDown,
                    color: t.muted,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One muscle of an opened group, set in from it: its plain name over its
/// anatomical one, and its amount or its tick at the end.
class _MuscleRow extends StatelessWidget {
  final String name;
  final String sub;
  final String? value;
  final bool quiet;
  final bool? ticked;
  final VoidCallback onTap;

  const _MuscleRow({
    super.key,
    required this.name,
    required this.sub,
    this.value,
    this.quiet = false,
    this.ticked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final body = TextStyle(fontSize: t.size.body, fontWeight: t.weight.bold);
    final on = ticked ?? false;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          decoration: BoxDecoration(border: RowLines(t.hairline)),
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin + 38,
            8,
            FlatSection.margin,
            8,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: body.copyWith(color: t.text)),
                    if (sub.isNotEmpty)
                      Text(
                        sub,
                        style: TextStyle(
                          fontSize: t.size.small,
                          color: t.muted,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              if (value case final value?) ...[
                Text(
                  value,
                  style: body.copyWith(color: quiet ? t.muted : t.text),
                ),
                const SizedBox(width: 6),
                Icon(AppIcons.forward, size: 16, color: t.muted),
              ] else
                Semantics(
                  checked: on,
                  child: Icon(
                    on ? AppIcons.checkCircle : AppIcons.circle,
                    size: t.size.title,
                    color: on ? t.primary : t.muted,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
