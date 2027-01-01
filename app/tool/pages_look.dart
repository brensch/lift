/// The app's own pages with the figure on them, one after another by
/// themselves, on an account made up here on the real core with nobody signed
/// in: to see and measure them on a simulator. The log says which step it is
/// at. `flutter run -t tool/pages_look.dart`.
library;

import 'dart:async';
import 'dart:io';
import 'dart:ui' show FramePhase;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/exercises.dart';
import 'package:schlift/providers/auth_provider.dart';
import 'package:schlift/screens/home/home_screen.dart';
import 'package:schlift/screens/muscles/muscles_page.dart';
import 'package:schlift/services/account_sync.dart';
import 'package:schlift/services/auth_service.dart';
import 'package:schlift/services/grpc_client.dart';
import 'package:schlift/services/wearable_bridge_service.dart';
import 'package:schlift/theme/app_theme.dart';
import 'package:schlift/widgets/exercise_finder.dart';
import 'package:schlift/widgets/exercise_info.dart';

import '../test/support/packed.dart';
import '../test/support/provider_harness.dart';

const _lifts = {'bench_press': (185.0, 8), 'squat': (225.0, 5)};
final _nowhere = GrpcClient(host: '127.0.0.1', port: 1);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final h = await ProviderHarness.boot();
  await h.settings.load();
  await h.core.receive(
    packed([
      event(1, 'small', 1, {
        'muscleGroupsOrdered': {'ids': <String>[]},
      }),
    ]),
  );
  await h.seedHistory(_lifts);
  await h.provider.refreshHome();
  await h.provider.saveTemplate(
    WorkoutTemplate(name: 'Both', exercises: _lifts.keys, inRotation: true),
  );
  runApp(_Pages(h));
}

class _Pages extends StatefulWidget {
  final ProviderHarness on;

  const _Pages(this.on);

  @override
  State<_Pages> createState() => _PagesState();
}

class _PagesState extends State<_Pages> {
  final _navigator = GlobalKey<NavigatorState>();
  final _spans = <FrameTiming>[];
  Widget _shown = const Scaffold();

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_spans.addAll);
    unawaited(_run());
  }

  Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  void _show(Widget page) => setState(() => _shown = page);

  void _open(Widget page) => unawaited(
    _navigator.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => page),
    ),
  );

  void _say(String step) {
    final spans = _spans.toList();
    _spans.clear();
    var times = '';
    if (spans.length > 20) {
      int at(Duration Function(FrameTiming) of, double share) {
        final all = [for (final f in spans) of(f).inMicroseconds]..sort();
        return all[((all.length - 1) * share).round()];
      }

      final from = spans.first.timestampInMicroseconds(FramePhase.vsyncStart);
      final to = spans.last.timestampInMicroseconds(FramePhase.vsyncStart);
      times =
          ' fps ${((spans.length - 1) * 1e6 / (to - from)).toStringAsFixed(1)}'
          ' build ${at((f) => f.buildDuration, .5)}/'
          '${at((f) => f.buildDuration, .99)}'
          ' raster ${at((f) => f.rasterDuration, .5)}/'
          '${at((f) => f.rasterDuration, .99)} us';
    }
    debugPrint('LOOK $step ${ProcessInfo.currentRss ~/ (1 << 20)} MB$times');
  }

  /// The page's longest list, to scroll without a finger.
  ScrollPosition? _list() {
    ScrollPosition? longest;
    void look(Element at) {
      if (at is StatefulElement && at.state is ScrollableState) {
        final position = (at.state as ScrollableState).position;
        if (position.hasContentDimensions &&
            position.axis == Axis.vertical &&
            position.maxScrollExtent > (longest?.maxScrollExtent ?? 0)) {
          longest = position;
        }
      }
      at.visitChildren(look);
    }

    _navigator.currentContext!.visitChildElements(look);
    return longest;
  }

  Future<void> _step(String name, int ms) async {
    _spans.clear();
    debugPrint('LOOK now $name');
    await _wait(ms);
    _say(name);
  }

  Future<void> _run() async {
    await _wait(4000);
    _show(const Scaffold(body: HomeScreen()));
    await _wait(3000);
    await _step('home', 9000);
    for (final key in ['squat', 'bench_press']) {
      _open(ExerciseInfoPage(exercise: key));
      await _wait(2000);
      await _step(key, 12000);
      _navigator.currentState!.pop();
      await _wait(1500);
    }
    _open(const MusclesPage());
    await _wait(2000);
    await _step('muscles', 7000);
    _navigator.currentState!.pop();
    await _step('home_again', 5000);
    _open(const FindExercisesPage(already: {}, looks: true));
    await _wait(4000);
    await _step('list', 9000);
    final list = _list();
    debugPrint('LOOK length ${list?.maxScrollExtent.round()}');
    if (list != null) {
      _spans.clear();
      for (var i = 1; i <= 8; i++) {
        await list.animateTo(
          i * 1400.0,
          duration: const Duration(milliseconds: 1600),
          curve: Curves.easeInOut,
        );
        await _wait(400);
      }
      _say('scrolling');
      await _step('list_lower', 7000);
      list.jumpTo(list.maxScrollExtent * 0.6);
      await _step('list_far', 7000);
    }
    // A page over the list, and back to it.
    for (var i = 0; i < 6; i++) {
      _open(ExerciseInfoPage(exercise: i.isEven ? 'deadlift' : 'pull_up'));
      await _wait(1100);
      _navigator.currentState!.pop();
      await _wait(700);
    }
    await _step('list_after_pages', 6000);
    _navigator.currentState!.pop();
    await _wait(1500);
    // Rows, and an open page, given another exercise where they are.
    final keys = [
      'squat', 'bench_press', 'deadlift', 'pull_up', 'lunge', 'hip_thrust', //
      'barbell_row', 'overhead_press', 'barbell_curl', 'plank', 'push_up',
      'leg_press', 'chin_up', 'lat_pulldown', 'calf_raise',
    ].where((k) => ExerciseCatalog.of(k) != null).toList();
    for (var round = 0; round < 12; round++) {
      String key(int i) => keys[(round * 4 + i) % keys.length];
      _show(
        Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                SizedBox(
                  height: 320,
                  child: ExercisePicture(exercise: ExerciseCatalog.of(key(0))!),
                ),
                for (var i = 1; i < 6; i++)
                  SizedBox(
                    height: 70,
                    child: ExercisePicture(
                      exercise: ExerciseCatalog.of(key(i))!,
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await _wait(900);
    }
    await _step('swapped_rows', 5000);
    _show(const Scaffold(body: HomeScreen()));
    await _wait(1500);
    await _step('home_last', 6000);
    _say('after');
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: widget.on.provider),
      ChangeNotifierProvider.value(value: widget.on.settings),
      ChangeNotifierProvider(
        create: (_) => AuthProvider(
          authService: AuthService(grpcClient: _nowhere),
          grpcClient: _nowhere,
        ),
      ),
      Provider<WearableBridgeService>.value(value: NoopWearableBridgeService()),
      ChangeNotifierProvider(create: (_) => AccountSync(_nowhere)),
    ],
    child: MaterialApp(
      navigatorKey: _navigator,
      theme: AppTheme.theme,
      debugShowCheckedModeBanner: false,
      home: Builder(builder: (_) => _shown),
    ),
  );
}
