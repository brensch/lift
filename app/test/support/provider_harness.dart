/// Boots a real sandbox WorkoutProvider (the tutorial's kind, which touches
/// no platform) against the real core, on an in-memory account, with prefs
/// mocked. The core is the host build of app/native
/// (`cargo build -p schlift_native`; `make test-app` does it first).
library;

import 'dart:convert';
import 'dart:io';

import 'package:fixnum/fixnum.dart';
import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show ExternalLibrary;
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/account.pb.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/providers/settings_provider.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/local_core.dart';
import 'package:schlift/services/workout_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Load the host build of the core. Tests run from app/.
Future<void> loadCore() {
  // An app has the core in it.
  if (Platform.isIOS) return LocalCore.init();
  final lib = Platform.isMacOS
      ? 'libschlift_native.dylib'
      : Platform.isWindows
      ? 'schlift_native.dll'
      : 'libschlift_native.so';
  return LocalCore.init(
    library: ExternalLibrary.open(
      '${Directory.current.path}/../target/debug/$lib',
    ),
  );
}

/// The workout the live one was started from, as the programme has it now.
Future<Map<String, dynamic>> legsOf(ProviderHarness h) async {
  final program = await h.service.getProgram();
  final doc = jsonDecode(program.programJson) as Map<String, dynamic>;
  final workouts = (doc['workouts'] as List).cast<Map<String, dynamic>>();
  return workouts.firstWhere((w) => w['id'] == h.provider.workout!.templateId);
}

class ProviderHarness {
  final LocalCore core;
  final WorkoutServiceWrapper service;
  final WorkoutProvider provider;
  final SettingsProvider settings;

  ProviderHarness._(this.core, this.service, this.provider, this.settings);

  /// Call once per test, after ensureInitialized.
  static Future<ProviderHarness> boot() async {
    SharedPreferences.setMockInitialValues({});
    await loadCore();
    final core = await LocalCore.memory('test');
    final service = WorkoutServiceWrapper(FixedCore(core));
    final settings = SettingsProvider(service);
    final provider = WorkoutProvider(service, settings, sandbox: true);
    return ProviderHarness._(core, service, provider, settings);
  }

  void dispose() {
    provider.dispose();
    core.close();
  }

  /// A finished session yesterday of each lift in [lifts]: three sets at
  /// its (weight lb, reps), every rep made — so a start plans from that
  /// history: no calibration ramp, no time off. [daysAgo] puts it further
  /// back.
  Future<void> seedHistory(
    Map<String, (double, int)> lifts, {
    int daysAgo = 1,
  }) async {
    final start = DateTime.now().millisecondsSinceEpoch - daysAgo * 86400000;
    const id = 'seed';
    final proposed = <ProposedSet>[];
    final completed = <CompletedSet>[];
    var t = start;
    for (final MapEntry(key: exercise, value: (weight, reps))
        in lifts.entries) {
      for (var i = 0; i < 3; i++) {
        final setId = '$id-${proposed.length}';
        proposed.add(
          ProposedSet(
            id: setId,
            workoutId: id,
            workoutOrder: proposed.length,
            exercise: exercise,
            targetReps: reps,
            targetWeight: weight,
            restSeconds: 120,
          ),
        );
        t += 160000;
        completed.add(
          CompletedSet(
            id: '$setId-done',
            workoutId: id,
            proposedSetId: setId,
            actualReps: reps,
            actualWeight: weight,
            endedAtMs: Int64(t),
            restUntilMs: Int64(t + 120000),
          ),
        );
      }
    }
    await core.call(
      'ImportHistory',
      ImportHistory(
        workouts: [
          ImportedWorkout(
            workout: Workout(
              id: id,
              name: 'Seed',
              startedAtMs: Int64(start),
              endedAtMs: Int64(t + 60000),
            ),
            proposedSets: proposed,
            completedSets: completed,
          ),
        ],
      ),
      ImportHistoryResponse.fromBuffer,
    );
    await provider.loadActiveWorkout('test');
  }

  /// Start a workout of [exercises], as the app does.
  Future<void> start(List<String> exercises) async {
    await provider.startWorkout('Test', exercises: exercises);
  }

  List<ProposedSet> working(String exercise) => provider.proposedSets
      .where((s) => s.exercise == exercise && !s.warmup)
      .toList();
}
