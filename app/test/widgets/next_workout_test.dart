/// Home's next workout: its dates and its name fit, whatever they are.
library;

import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/services/local_core.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/day_marks.dart';
import 'package:schlift/widgets/next_workout.dart';
import 'package:schlift/widgets/schedule_calendar.dart';

class _NoAccount implements CoreSource {
  @override
  Future<LocalCore> get ready => Completer<LocalCore>().future;
  @override
  int get generation => 0;
}

void main() {
  testWidgets('a date stays on one line, in large text on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 12, 21, 12);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: SettingsProvider(WorkoutServiceWrapper(_NoAccount())),
        child: MaterialApp(
          theme: AppTheme.theme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 900),
              textScaler: TextScaler.linear(1.6),
            ),
            child: Scaffold(
              body: SingleChildScrollView(
                child: NextWorkoutSection(
                  dueAtMs: now.millisecondsSinceEpoch,
                  workout: 'Lower',
                  startedAtMs: const [],
                  now: now,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // One figure and two are the same height: neither wraps, and neither
    // shrinks more than the other.
    final heights = {
      for (final day in ['9', '21', '31'])
        if (find.text(day).evaluate().isNotEmpty)
          tester.getRect(find.text(day).first).height.round(),
    };
    expect(heights, hasLength(1));
    expect(heights.single, lessThan(16 * 1.6 * 1.6));
  });

  testWidgets('a day is marked the same on Home and in Schedule', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412 * 3, 1200 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 12, 21, 12);
    final done = DateTime(2026, 12, 18, 9);
    final coming = DateTime(2026, 12, 23, 9);
    final marks = <List<(String, Color?)>>[];
    for (final calendar in [
      NextWorkoutSection(
        dueAtMs: coming.millisecondsSinceEpoch,
        workout: 'Lower',
        startedAtMs: [done.millisecondsSinceEpoch],
        now: now,
      ),
      ScheduleCalendar(
        days: {
          calendarDay(done): const [CalendarEntry(name: 'A', workoutId: 'a')],
          calendarDay(coming): const [CalendarEntry(name: 'B')],
        },
        first: DateTime(2026, 12),
        last: DateTime(2026, 12),
        now: now,
        onOpen: (_) {},
      ),
    ]) {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: SettingsProvider(WorkoutServiceWrapper(_NoAccount())),
          child: MaterialApp(
            theme: AppTheme.theme,
            home: Scaffold(body: SingleChildScrollView(child: calendar)),
          ),
        ),
      );
      marks.add([
        for (final day in find.byType(DayMarks).evaluate())
          for (final dot
              in find
                  .descendant(
                    of: find.byElementPredicate((e) => e == day),
                    matching: find.byType(Container),
                  )
                  .evaluate())
            (
              (day.widget as DayMarks).done.single ? 'done' : 'coming',
              ((dot.widget as Container).decoration as BoxDecoration?)?.color,
            ),
      ]);
    }
    expect(marks.first, hasLength(2));
    expect(marks.first.map((m) => m.$2).toSet(), hasLength(2));
    expect(marks.last, marks.first);
  });

  testWidgets('a long name is all there, smaller', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 12, 21, 12);
    final sizes = <double>[];
    for (final name in [
      'Lower',
      'Upper Body Push and Accessories',
      'Single-Leg Romanian Deadlift and Hamstrings',
    ]) {
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: SettingsProvider(WorkoutServiceWrapper(_NoAccount())),
          child: MaterialApp(
            theme: AppTheme.theme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: NextWorkoutSection(
                  dueAtMs: now.millisecondsSinceEpoch,
                  workout: name,
                  startedAtMs: const [],
                  now: now,
                  onOpen: () {},
                  onOpenBody: () {},
                ),
              ),
            ),
          ),
        ),
      );
      final heading = find.textContaining(name, findRichText: true).first;
      final text = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: heading,
          matching: find.byType(RichText),
          matchRoot: true,
        ),
      );
      expect(text.didExceedMaxLines, isFalse, reason: name);
      sizes.add(
        text.text.getSpanForPosition(const TextPosition(offset: 0)) == null
            ? 0
            : (text.text as TextSpan).children!.first.style!.fontSize!,
      );
    }
    expect(sizes.first, greaterThan(sizes.last));
  });
}
