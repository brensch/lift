import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/workout/v1/group.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/providers/multiplayer_provider.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/dialogs/participant_workout_modal.dart';

class _NoSession extends ChangeNotifier implements MultiplayerProvider {
  @override
  List<ParticipantStatus> get participants => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A partner's workout says whose it is and which, in the bar itself.
void main() {
  testWidgets('their name and workout are beside the back arrow', (
    tester,
  ) async {
    await tester.pumpWidget(
      ChangeNotifierProvider<MultiplayerProvider>(
        create: (_) => _NoSession(),
        child: MaterialApp(
          theme: AppTheme.theme,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showParticipantWorkoutModal(
                context,
                ParticipantStatus(
                  user: User(id: 'u', name: 'ladish'),
                  activeWorkout: Workout(id: 'w', name: 'StrongLifts B'),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    final bar = tester.getRect(find.byType(AppBar));
    for (final text in ['ladish', 'StrongLifts B']) {
      expect(bar.contains(tester.getCenter(find.text(text))), isTrue);
    }
    expect(
      tester.getRect(find.byType(BackButton)).right,
      lessThan(tester.getRect(find.text('ladish')).left),
    );
    expect(tester.takeException(), isNull);
  });
}
