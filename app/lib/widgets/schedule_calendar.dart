/// A month of days, swiped or stepped left and right: the workouts done on
/// each, back as far as there are any, and those coming, as the program
/// projects them. A day tapped lists its workouts under the month.
library;

import 'package:material_ui/material_ui.dart';

import '../gen/copy.dart';
import '../theme/app_icons.dart';
import '../theme/theme_spec.dart';
import 'common/flat.dart';

/// A workout on a day: one done (with its id, to open it) or one coming.
class CalendarEntry {
  final String name;

  /// Set when it was done: the workout to open.
  final String? workoutId;

  const CalendarEntry({required this.name, this.workoutId});

  bool get done => workoutId != null;
}

/// The key a day goes by: its date, at local midnight.
DateTime calendarDay(DateTime at) => DateTime(at.year, at.month, at.day);

class ScheduleCalendar extends StatefulWidget {
  /// The workouts on each day ([calendarDay]), done before coming.
  final Map<DateTime, List<CalendarEntry>> days;

  /// The first and last months it goes to.
  final DateTime first;
  final DateTime last;

  final DateTime now;

  /// A done workout tapped.
  final void Function(String workoutId) onOpen;

  const ScheduleCalendar({
    super.key,
    required this.days,
    required this.first,
    required this.last,
    required this.now,
    required this.onOpen,
  });

  @override
  State<ScheduleCalendar> createState() => _ScheduleCalendarState();
}

class _ScheduleCalendarState extends State<ScheduleCalendar> {
  late final int _months =
      _monthIndex(widget.last) - _monthIndex(widget.first) + 1;
  late final _pages = PageController(initialPage: _pageOf(widget.now));
  late int _page = _pageOf(widget.now);
  late DateTime _selected = calendarDay(widget.now);

  static int _monthIndex(DateTime d) => d.year * 12 + d.month - 1;

  int _pageOf(DateTime d) => (_monthIndex(d) - _monthIndex(widget.first))
      .clamp(0, _months - 1)
      .toInt();

  DateTime _month(int page) =>
      DateTime(widget.first.year, widget.first.month + page);

  /// Height of a week's row: the date and its marks.
  static const _rowHeight = 48.0;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _step(int by) => _pages.animateToPage(
    _page + by,
    duration: const Duration(milliseconds: 220),
    curve: Curves.easeOut,
  );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final n = copy.next;
    final month = _month(_page);
    final shown = widget.days[_selected] ?? const <CalendarEntry>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The month, and the arrows either side of it.
        Row(
          children: [
            IconButton(
              tooltip: n.previousMonth,
              onPressed: _page > 0 ? () => _step(-1) : null,
              icon: const Icon(AppIcons.backward),
            ),
            Expanded(
              child: Text(
                '${n.months[month.month - 1]} ${month.year}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: t.size.title,
                  fontWeight: t.weight.heavy,
                  color: t.text,
                ),
              ),
            ),
            IconButton(
              tooltip: n.nextMonth,
              onPressed: _page < _months - 1 ? () => _step(1) : null,
              icon: const Icon(AppIcons.forward),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            for (final d in n.daysShort)
              Expanded(
                child: Text(
                  d,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: t.size.small,
                    fontWeight: t.weight.bold,
                    color: t.muted,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // A line under the last week, as over each: the month ruled top
        // to bottom.
        Container(
          height: _rowHeight * 6 + 2,
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          child: PageView.builder(
            controller: _pages,
            itemCount: _months,
            onPageChanged: (page) => setState(() => _page = page),
            itemBuilder: (context, page) => _MonthGrid(
              month: _month(page),
              days: widget.days,
              today: calendarDay(widget.now),
              selected: _selected,
              rowHeight: _rowHeight,
              onSelect: (day) => setState(() => _selected = day),
            ),
          ),
        ),
        // The day picked, a line under it: what was done, and what is
        // coming.
        Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: t.hairline)),
          ),
          padding: const EdgeInsets.fromLTRB(
            FlatSection.margin,
            12,
            FlatSection.margin,
            12,
          ),
          child: Text(
            _dayTitle(_selected),
            style: TextStyle(
              fontSize: t.size.bodyLg,
              fontWeight: t.weight.heavy,
              color: t.text,
            ),
          ),
        ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              FlatSection.margin,
              6,
              FlatSection.margin,
              14,
            ),
            child: Text(
              n.nothingOnDay,
              style: TextStyle(fontSize: t.size.body, color: t.muted),
            ),
          )
        else
          for (final e in shown)
            FlatRow(
              label: e.name,
              subtitle: e.done ? n.done : n.planned,
              onTap: e.done ? () => widget.onOpen(e.workoutId!) : null,
            ),
      ],
    );
  }

  /// "Tue 15 Dec".
  static String _dayTitle(DateTime day) {
    final n = copy.next;
    return '${n.daysShort[day.weekday - 1]} ${day.day} '
        '${n.months[day.month - 1]}';
  }
}

/// A month's weeks, Monday first, six rows so every month is as tall.
class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final Map<DateTime, List<CalendarEntry>> days;
  final DateTime today;
  final DateTime selected;
  final double rowHeight;
  final ValueChanged<DateTime> onSelect;

  const _MonthGrid({
    required this.month,
    required this.days,
    required this.today,
    required this.selected,
    required this.rowHeight,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    // The Monday on or before the 1st.
    final first = DateTime(month.year, month.month);
    final start = DateTime(first.year, first.month, 2 - first.weekday);
    Widget cell(DateTime day) => _DayCell(
      day: day,
      inMonth: day.month == month.month,
      entries: days[day] ?? const [],
      today: today,
      selected: selected,
      onSelect: onSelect,
    );
    return Column(
      children: [
        for (var w = 0; w < 6; w++)
          Container(
            height: rowHeight,
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: context.tokens.hairline)),
            ),
            child: Row(
              children: [
                for (var d = 0; d < 7; d++)
                  Expanded(
                    child: cell(
                      DateTime(start.year, start.month, start.day + w * 7 + d),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A day: its date, and a mark for each workout on it, filled for one done
/// and ringed for one coming.
class _DayCell extends StatelessWidget {
  final DateTime day;
  final bool inMonth;
  final List<CalendarEntry> entries;
  final DateTime today;
  final DateTime selected;
  final ValueChanged<DateTime> onSelect;

  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.entries,
    required this.today,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final isToday = day == today;
    final isSelected = day == selected;
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Material(
        color: isSelected
            ? t.primary.withValues(alpha: 0.14)
            : Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: t.brSm,
          side: isToday
              ? BorderSide(color: t.primary, width: 1.5)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelect(day),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${day.day}',
                style: t.mono(
                  TextStyle(
                    fontSize: t.size.body,
                    fontWeight: isToday ? t.weight.heavy : t.weight.bold,
                    color: !inMonth
                        ? t.muted.withValues(alpha: 0.5)
                        : isToday
                        ? t.primary
                        : t.text,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                height: 7,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 3,
                  children: [
                    for (final e in entries.take(3))
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: e.done ? t.primary : null,
                          border: e.done
                              ? null
                              : Border.all(color: t.primary, width: 1.5),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
