/// Home's next workout: the calendar sits in the middle of its half, which
/// the body beside it makes as tall as it is.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/services/local_core.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/next_workout.dart';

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

  testWidgets('the calendar is in the middle of its half', (tester) async {
    tester.view.physicalSize = const Size(412 * 3, 900 * 3);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final now = DateTime(2026, 12, 21, 12);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: SettingsProvider(WorkoutServiceWrapper(_NoAccount())),
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: NextWorkoutSection(
                dueAtMs: now.millisecondsSinceEpoch,
                workout: 'Lower',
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
    // The calendar: from its day letters' top to its last day's bottom
    // (the day under its number, dot and all).
    final top = tester.getRect(find.text('M')).top;
    final lastDay = find.ancestor(
      of: find.text('3'),
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_DayCell',
      ),
    );
    final bottom = tester.getRect(lastDay).bottom;
    // Its half: the row of the two halves, under the heading.
    final half = tester.getRect(
      find.ancestor(of: find.text('M'), matching: find.byType(InkWell)).first,
    );
    // Taller than the calendar (the body makes it so), the room shared
    // above and below it.
    expect(half.height, greaterThan(bottom - top + 40));
    expect(top - half.top, moreOrLessEquals(half.bottom - bottom, epsilon: 4));
  });
}
