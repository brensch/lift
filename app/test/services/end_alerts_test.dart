/// What ends in a workout rings once, on time: by the app when it is on
/// screen, by the phone when it isn't. Every test here runs for every kind
/// there is, through the real provider, so one that behaves unlike the
/// others fails.
library;

import 'dart:async';
import 'dart:io' show sleep;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/logic/clock.dart';
import 'package:schlift/logic/session_state.dart';
import 'package:schlift/providers/workout_provider.dart';
import 'package:schlift/services/app_logger.dart';
import 'package:schlift/services/end_alerts.dart';
import 'package:schlift/services/notification_service.dart';
import 'package:schlift/services/permissions_service.dart';

import '../support/provider_harness.dart';

/// The phone's own list of what is booked with it, by id, and what it was
/// asked in what order.
class FakePhone {
  final booked = <int, Map<Object?, Object?>>{};
  final asked = <String>[];

  /// The ids of the alerts in its shade.
  final shown = <int>{};
  var buzzes = 0;

  /// Refuses a booking with this error while it says so.
  String? Function(Map<Object?, Object?> booking)? refuse;

  /// What its next cancel waits for.
  Future<void>? late;

  /// The calls it never answers, by their name.
  final silent = <String>{};

  void listen() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('dexterous.com/flutter/local_notifications'),
      (call) async {
        final args = call.arguments;
        if (silent.contains(call.method)) return Completer<Object?>().future;
        switch (call.method) {
          case 'zonedSchedule':
            final booking = args as Map<Object?, Object?>;
            final id = booking['id']! as int;
            asked.add('book $id');
            final error = refuse?.call(booking);
            if (error != null) throw PlatformException(code: error);
            booked[id] = booking;
          case 'cancel':
            final id = (args as Map)['id'] as int;
            await late;
            asked.add('cancel $id');
            booked.remove(id);
            shown.remove(id);
          case 'show':
            final id = (args as Map)['id'] as int;
            asked.add('show $id');
            shown.add(id);
          case 'pendingNotificationRequests':
            return [
              for (final id in booked.keys) {'id': id},
            ];
          case 'getActiveNotifications':
            return [
              for (final id in shown) {'id': id},
            ];
        }
        return null;
      },
    );
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') buzzes++;
      return null;
    });
  }

  /// The ids of what is booked, but for the reminders.
  Iterable<int> get endings => booked.keys.where(
    (id) => id != NotificationService.dueId && id != NotificationService.yearId,
  );

  Map<Object?, Object?> android(int id) =>
      booked[id]!['platformSpecifics']! as Map<Object?, Object?>;
}

/// One kind of ending: how it starts, to end [int] seconds from now, and
/// how it is stopped before that.
typedef Case = ({
  String name,
  Future<int> Function(WorkoutProvider p, int seconds) start,
  Future<void> Function(WorkoutProvider p) stop,
});

ProposedSet _next(WorkoutProvider p, String exercise) => p.proposedSets
    .firstWhere((s) => !s.warmup && s.exercise == exercise && !_done(p, s));

bool _done(WorkoutProvider p, ProposedSet s) =>
    p.completedSets.any((c) => c.proposedSetId == s.id);

Future<void> _finishPlank(WorkoutProvider p) =>
    p.completeSet(_next(p, 'plank').id, 5, 0);

final cases = <Case>[
  (
    name: 'a rest',
    start: (p, seconds) async {
      final set = _next(p, 'lateral_raise');
      final doneAt = Clock.nowMs() - (set.restSeconds - seconds) * 1000;
      await p.startSet(set.id, startedAtMs: doneAt - 30000);
      await p.completeSet(set.id, 10, set.targetWeight, completedAtMs: doneAt);
      expect(p.stateSnapshot!.state, WorkoutState.WORKOUT_STATE_RESTING);
      return NotificationService.restId;
    },
    stop: (p) => p.startSet(_next(p, 'lateral_raise').id),
  ),
  (
    name: 'a timed set',
    start: (p, seconds) async {
      if (p.workout!.liftingSetId.isNotEmpty) await _finishPlank(p);
      final set = _next(p, 'plank');
      await p.startSet(
        set.id,
        startedAtMs: Clock.nowMs() - (set.targetReps - seconds) * 1000,
      );
      expect(timedSetEndMs(p.stateSnapshot!), isNotNull);
      return NotificationService.restId;
    },
    // Done early, and the rest after it cut short.
    stop: (p) async {
      await _finishPlank(p);
      await p.startSet(_next(p, 'lateral_raise').id);
    },
  ),
  (
    name: 'a timer',
    start: (p, seconds) async {
      final w =
          p.timers.of(p.workout!.id).firstOrNull ??
          p.timers.addTimer(p.workout!.id, Duration(seconds: seconds));
      p.timers.setLength(w, Duration(seconds: seconds));
      p.timers.toggle(w);
      return NotificationService.timerId(w.id);
    },
    stop: (p) async => p.timers.toggle(p.timers.of(p.workout!.id).single),
  ),
];

/// A phone whose owner wants no notifications.
class _Refused extends PermissionsPlatform {
  @override
  Future<PermissionState> state(AppPermission p) async => PermissionState.off;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final phone = FakePhone();

  setUp(() async {
    phone
      ..booked.clear()
      ..shown.clear()
      ..refuse = null
      ..late = null
      ..silent.clear()
      ..listen();
    await NotificationService.init();
  });

  for (final c in cases) {
    group(c.name, () {
      late ProviderHarness h;
      late WorkoutProvider p;

      setUp(() async {
        h = await ProviderHarness.boot();
        await h.seedHistory({'lateral_raise': (20, 10)});
        p = WorkoutProvider(h.service, h.settings)
          ..didChangeAppLifecycleState(AppLifecycleState.resumed);
        await p.startWorkout('Test', exercises: ['lateral_raise', 'plank']);
        await pumpEventQueue();
        phone
          ..asked.clear()
          ..buzzes = 0;
      });

      tearDown(() {
        p.timers.keepOnly(null);
        p.dispose();
        h.dispose();
      });

      void leave() => p
        ..didChangeAppLifecycleState(AppLifecycleState.inactive)
        ..didChangeAppLifecycleState(AppLifecycleState.hidden)
        ..didChangeAppLifecycleState(AppLifecycleState.paused);
      void back() => p
        ..didChangeAppLifecycleState(AppLifecycleState.hidden)
        ..didChangeAppLifecycleState(AppLifecycleState.inactive)
        ..didChangeAppLifecycleState(AppLifecycleState.resumed);
      Future<void> wait(int ms) async {
        await Future<void>.delayed(Duration(milliseconds: ms));
        await pumpEventQueue();
      }

      test('swiped away in the app switcher, the phone rings', () async {
        await c.start(p, 2);
        // All an app hears of it before it is gone.
        p.didChangeAppLifecycleState(AppLifecycleState.inactive);
        await pumpEventQueue();
        expect(phone.endings, hasLength(1));
        // Or it is only covered, by the shade: one rings, and that is it.
        await wait(2500);
        expect(phone.buzzes, 0);
        p.didChangeAppLifecycleState(AppLifecycleState.resumed);
        await wait(300);
        expect(phone.buzzes, 0);
      });

      test('covered, with notifications refused, the app rings', () async {
        final permissions = PermissionsService.instance;
        addTearDown(() => PermissionsService.instance = permissions);
        PermissionsService.instance = PermissionsService(platform: _Refused());
        await PermissionsService.instance.refresh();
        await c.start(p, 1);
        p.didChangeAppLifecycleState(AppLifecycleState.inactive);
        await wait(2500);
        expect(phone.buzzes, 5);
      });

      test('covered and back in time, the app rings', () async {
        await c.start(p, 2);
        p
          ..didChangeAppLifecycleState(AppLifecycleState.inactive)
          ..didChangeAppLifecycleState(AppLifecycleState.resumed);
        await wait(3500);
        expect(phone.endings, isEmpty);
        expect(phone.buzzes, 5);
      });

      test('on screen the app rings, once, and books nothing', () async {
        await c.start(p, 1);
        await wait(2500);
        expect(phone.buzzes, 5, reason: 'one cue is five buzzes');
        expect(phone.asked.where((a) => a.startsWith('book')), isEmpty);
        await wait(1500);
        expect(phone.buzzes, 5);
      });

      test('off screen the phone rings, and the app says nothing', () async {
        final id = await c.start(p, 2);
        leave();
        await pumpEventQueue();
        expect(phone.endings, [id]);
        phone.asked.clear();
        await wait(3000);
        expect(phone.asked, isEmpty, reason: 'it is ringing: left alone');
        expect(phone.buzzes, 0);
        back();
        await wait(300);
        expect(phone.buzzes, 0, reason: 'the phone rang for it');
        expect(phone.endings, isEmpty, reason: 'its alert goes on coming back');
      });

      String? noExactAlarms(Map<Object?, Object?> booking) =>
          (booking['platformSpecifics']! as Map)['scheduleMode'] ==
              'exactAllowWhileIdle'
          ? 'exact_alarms_not_permitted'
          : null;

      test('no exact alarms, asleep past the end: silent when back', () async {
        phone.refuse = noExactAlarms;
        await c.start(p, 1);
        leave();
        await pumpEventQueue();
        phone.asked.clear();
        sleep(const Duration(seconds: 2));
        back();
        await wait(300);
        expect(phone.asked.where((a) => a.startsWith('show')), isEmpty);
        expect(phone.buzzes, 0);
        expect(phone.endings, isEmpty);
      });

      test('no exact alarms: on time while the app still runs', () async {
        phone.refuse = noExactAlarms;
        final id = await c.start(p, 2);
        leave();
        await pumpEventQueue();
        expect(phone.endings, [id], reason: 'booked, should the app go');
        phone.asked.clear();
        await wait(3000);
        expect(phone.asked, ['cancel $id', 'show $id']);
        expect(phone.buzzes, 0);
      });

      test('no exact alarms, and the phone rang first: not again', () async {
        phone.refuse = noExactAlarms;
        final id = await c.start(p, 2);
        leave();
        await pumpEventQueue();
        phone.booked.remove(id);
        phone.shown.add(id);
        phone.asked.clear();
        await wait(3000);
        expect(phone.asked, isEmpty);
      });

      test('started off screen it is booked too', () async {
        leave();
        final id = await c.start(p, 40);
        await pumpEventQueue();
        expect(phone.endings, [id]);
      });

      test('it is booked to the second, as an alarm, with its sound', () async {
        leave();
        final id = await c.start(p, 40);
        await pumpEventQueue();
        final at = int.parse(phone.booked[id]!['payload']! as String);
        expect(at - Clock.nowMs(), closeTo(40000, 1500));
        final android = phone.android(id);
        expect(android['scheduleMode'], 'exactAllowWhileIdle');
        expect(android['category'], 'alarm');
        expect(android['importance'], Importance.high.value);
        expect(android['sound'], 'sound_microwave_ding');
      });

      test('back before the end, it is the app\'s again', () async {
        await c.start(p, 2);
        leave();
        await pumpEventQueue();
        back();
        await pumpEventQueue();
        expect(phone.endings, isEmpty);
        await wait(3500);
        expect(phone.buzzes, 5);
        expect(phone.endings, isEmpty);
      });

      test('stopped off screen, nothing rings', () async {
        await c.start(p, 40);
        leave();
        await pumpEventQueue();
        await c.stop(p);
        await pumpEventQueue();
        expect(phone.endings, isEmpty);
        back();
        leave();
        await pumpEventQueue();
        expect(phone.endings, isEmpty, reason: 'nor booked on leaving again');
      });

      test('the workout thrown away, nothing rings', () async {
        await c.start(p, 40);
        leave();
        await pumpEventQueue();
        await p.discardWorkout();
        await pumpEventQueue();
        expect(phone.endings, isEmpty);
        back();
        leave();
        await pumpEventQueue();
        expect(phone.endings, isEmpty);
      });

      test('the app asleep past the end says nothing when it wakes', () async {
        await c.start(p, 2);
        leave();
        await pumpEventQueue();
        // Frozen: no timer of the app's runs meanwhile.
        sleep(const Duration(seconds: 5));
        back();
        await wait(300);
        expect(phone.buzzes, 0);
        expect(phone.endings, isEmpty);
      });

      test('again, the last alert untouched: it rings again', () async {
        leave();
        final id = await c.start(p, 1);
        await wait(2000);
        final first = phone.booked[id]!['payload'];
        phone.asked.clear();
        await c.start(p, 40);
        await pumpEventQueue();
        expect(phone.booked[id]!['payload'], isNot(first));
        expect(phone.asked.where((a) => a.endsWith(' $id')).take(2), [
          'cancel $id',
          'book $id',
        ], reason: 'the old alert goes, so that the new one rings');
      });
    });
  }

  group('the phone closed the app in a rest, and starts it off screen', () {
    late ProviderHarness h;
    late WorkoutProvider p;
    late WorkoutProvider again;

    setUp(() async {
      h = await ProviderHarness.boot();
      await h.seedHistory({'lateral_raise': (20, 10)});
      WorkoutProvider.iPhone = true;
      p = WorkoutProvider(h.service, h.settings)
        ..didChangeAppLifecycleState(AppLifecycleState.resumed);
      await p.startWorkout('Test', exercises: ['lateral_raise', 'plank']);
      p.didChangeAppLifecycleState(AppLifecycleState.inactive);
      await cases.first.start(p, 40);
      await pumpEventQueue();
      expect(phone.endings, [NotificationService.restId]);
      p.dispose();
      // No view, so no word of where the app is.
      TestWidgetsFlutterBinding.instance.resetInternalState();
      expect(WidgetsBinding.instance.lifecycleState, isNull);
      again = WorkoutProvider(h.service, h.settings);
    });

    tearDown(() {
      WorkoutProvider.iPhone = false;
      again.dispose();
      h.dispose();
    });

    Future<void> open() async {
      await again.loadActiveWorkout('test');
      await pumpEventQueue();
    }

    test('the rest still rings', () async {
      await open();
      expect(phone.endings, [NotificationService.restId]);
    });

    test('a set started on the watch, and it doesn\'t', () async {
      await open();
      await again.startSet(_next(again, 'lateral_raise').id);
      await pumpEventQueue();
      expect(phone.endings, isEmpty);
    });

    test('nor if the set had started before it was closed', () async {
      final set = _next(p, 'lateral_raise');
      final other = WorkoutProvider(h.service, h.settings, sandbox: true);
      await other.loadActiveWorkout('test');
      await other.startSet(set.id);
      other.dispose();
      await open();
      expect(phone.endings, isEmpty);
    });

    test('one that rang meanwhile is left to be seen', () async {
      phone.booked.remove(NotificationService.restId);
      phone.shown.add(NotificationService.restId);
      final other = WorkoutProvider(h.service, h.settings, sandbox: true);
      await other.loadActiveWorkout('test');
      await other.startSet(_next(other, 'lateral_raise').id);
      other.dispose();
      await open();
      expect(phone.shown, [NotificationService.restId]);
    });
  });

  test('a new end that has passed takes the old one\'s booking back', () async {
    final ends = EndAlerts(
      sound: () => 'boxing_bell',
      cue: (_) {},
      onScreen: false,
      booking: true,
    );
    Ending at(int inMs) => (
      kind: NotificationKind.rest,
      atMs: Clock.nowMs() + inMs,
      title: '',
      body: '',
    );
    ends.running(1, at(60000));
    await pumpEventQueue();
    expect(phone.endings, [1]);
    ends.running(1, at(-5000));
    await pumpEventQueue();
    expect(phone.endings, isEmpty);
  });

  group('a phone that never answers', () {
    Future<void> wait(int ms) =>
        Future<void>.delayed(Duration(milliseconds: ms));

    test('holds up no alert after it', () async {
      void book(int id) => NotificationService.book(
        id: id,
        kind: NotificationKind.rest,
        atMs: Clock.nowMs() + 600000,
        title: '',
        body: '',
        sound: 'boxing_bell',
      );
      phone.silent.add('cancel');
      book(7);
      await wait(4000);
      phone.silent.clear();
      book(8);
      await wait(500);
      expect(phone.booked, isEmpty, reason: 'it waits its turn');
      await wait(1000);
      expect(phone.booked.keys, [8]);
      // And we are told: nobody would know why it was silent. A StateError,
      // not a wait that ran out, which would be put down to no signal.
      final told = (await AppLogger.instance.read()).map(
        (e) => e.fields?['error'],
      );
      expect(told, contains('Bad state: unanswered'));
    });

    test('doesn\'t keep a workout from ending', () async {
      phone.silent.add('pendingNotificationRequests');
      await NotificationService.cancelWorkout().timeout(
        const Duration(seconds: 6),
      );
    });

    test(
      'one given up on, then taken back, isn\'t booked by its answer',
      () async {
        final answer = Completer<void>();
        phone.late = answer.future;
        final booking = NotificationService.book(
          id: 7,
          kind: NotificationKind.rest,
          atMs: Clock.nowMs() + 600000,
          title: '',
          body: '',
          sound: 'boxing_bell',
        );
        await booking;
        phone.late = null;
        await NotificationService.takeBack(7);
        answer.complete();
        await pumpEventQueue();
        expect(phone.booked, isEmpty);
      },
    );
  });

  group('booking', () {
    Future<void> book(NotificationKind kind, {int inMs = 60000}) =>
        NotificationService.book(
          id: 7,
          kind: kind,
          atMs: Clock.nowMs() + inMs,
          title: 'Title',
          body: 'Body',
          sound: 'boxing_bell',
        );

    for (final kind in [NotificationKind.rest, NotificationKind.timer]) {
      test(
        '${kind.name}: late rather than never without exact alarms',
        () async {
          phone.refuse = (b) =>
              (b['platformSpecifics']! as Map)['scheduleMode'] ==
                  'exactAllowWhileIdle'
              ? 'exact_alarms_not_permitted'
              : null;
          await book(kind);
          expect(phone.android(7)['scheduleMode'], 'inexactAllowWhileIdle');
          expect(phone.android(7)['sound'], 'sound_boxing_bell');
        },
      );

      test('${kind.name}: the phone\'s own sound if ours is missing', () async {
        phone.refuse = (b) => (b['platformSpecifics']! as Map)['sound'] == null
            ? null
            : 'invalid_sound';
        await book(kind);
        final android = phone.android(7);
        expect(android['sound'], isNull);
        expect(android['playSound'], isTrue);
        expect(android['channelId'], kind.plainChannel);
        expect(android['scheduleMode'], 'exactAllowWhileIdle');
      });

      test(
        '${kind.name}: neither allowed, it is booked all the same',
        () async {
          phone.refuse = (b) {
            final android = b['platformSpecifics']! as Map;
            if (android['sound'] != null) return 'invalid_sound';
            return android['scheduleMode'] == 'exactAllowWhileIdle'
                ? 'exact_alarms_not_permitted'
                : null;
          };
          await book(kind);
          expect(phone.booked.keys, [7]);
        },
      );

      test('${kind.name}: over as it is booked, it is due now', () async {
        await book(kind, inMs: -200);
        expect(phone.booked.keys, [7]);
        await book(kind, inMs: -60000);
        expect(phone.booked, isEmpty, reason: 'long over: not booked');
      });
    }

    for (final kind in [NotificationKind.due, NotificationKind.year]) {
      test(
        '${kind.name}: a reminder is quiet, and need not be exact',
        () async {
          await book(kind);
          final android = phone.android(7);
          expect(android['scheduleMode'], 'inexactAllowWhileIdle');
          expect(android['sound'], isNull);
          expect(android['category'], 'reminder');
          expect(android['importance'], Importance.defaultImportance.value);
          await book(kind, inMs: -200);
          expect(phone.booked, isEmpty);
        },
      );
    }

    test('taken back while it is being booked, it stays taken back', () async {
      final booking = book(NotificationKind.rest);
      final takingBack = NotificationService.takeBack(7);
      await Future.wait([booking, takingBack]);
      expect(phone.booked, isEmpty);
    });

    test(
      'an earlier run\'s endings go; reminders and this run\'s stay',
      () async {
        const reminder = NotificationService.dueId, push = 100001;
        final old = NotificationService.timerId(900);
        final ours = NotificationService.timerId(901);
        phone.booked
          ..[old] = {}
          ..[reminder] = {}
          ..[push] = {};
        await NotificationService.book(
          id: ours,
          kind: NotificationKind.timer,
          atMs: Clock.nowMs() + 60000,
          title: '',
          body: '',
          sound: 'boxing_bell',
        );
        await NotificationService.takeBackOld();
        expect(phone.booked.keys, unorderedEquals([reminder, push, ours]));
      },
    );
  });
}
