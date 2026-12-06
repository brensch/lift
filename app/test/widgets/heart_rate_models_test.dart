/// The heart-rate chart's maths: its phase bands, zones, viewport and the
/// samples a window draws.
library;

import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:schlift/gen/workout/v1/workout.pb.dart';
import 'package:schlift/theme/schlift_spec.dart';
import 'package:schlift/widgets/heart_rate/models.dart';

void main() {
  const start = 1761900000; // unix seconds
  const startMs = start * 1000;

  CompletedSet set(int startedAt, int endedAt, int restUntil) => CompletedSet(
    startedAtMs: Int64(startMs + startedAt * 1000),
    endedAtMs: Int64(startMs + endedAt * 1000),
    restUntilMs: Int64(startMs + restUntil * 1000),
  );

  group('phaseBands', () {
    const lifting = WorkoutPhase.lifting;
    const resting = WorkoutPhase.resting;
    const yapping = WorkoutPhase.yapping;

    test('lift, rest, then yapping once the rest runs out', () {
      final bands = phaseBands([
        set(0, 30, 120),
        set(150, 180, 300),
      ], startMs: startMs);
      expect(bands, const [
        PhaseBand(0, 30, lifting),
        PhaseBand(30, 120, resting),
        PhaseBand(120, 150, yapping),
        PhaseBand(150, 180, lifting),
        // Finished: the last rest runs to its end, no yapping after.
        PhaseBand(180, 300, resting),
      ]);
    });

    test('a set started before the rest ran out cuts the rest short', () {
      final bands = phaseBands([
        set(0, 30, 120),
        set(90, 120, 200),
      ], startMs: startMs);
      expect(bands.take(3), const [
        PhaseBand(0, 30, lifting),
        PhaseBand(30, 90, resting),
        PhaseBand(90, 120, lifting),
      ]);
    });

    test('a set with no rest after it is all yapping', () {
      final bands = phaseBands([
        set(0, 30, 30),
        set(120, 150, 150),
      ], startMs: startMs);
      expect(bands.take(3), const [
        PhaseBand(0, 30, lifting),
        PhaseBand(30, 120, yapping),
        PhaseBand(120, 150, lifting),
      ]);
    });

    test('live: the rest runs to now, then a lift in progress', () {
      expect(
        phaseBands([set(0, 30, 120)], startMs: startMs, liveNowSec: 100),
        const [PhaseBand(0, 30, lifting), PhaseBand(30, 100, resting)],
      );
      expect(
        phaseBands(
          [set(0, 30, 120)],
          startMs: startMs,
          liveNowSec: 200,
          liveLiftStartSec: 160,
        ),
        const [
          PhaseBand(0, 30, lifting),
          PhaseBand(30, 120, resting),
          PhaseBand(120, 160, yapping),
          PhaseBand(160, 200, lifting),
        ],
      );
    });

    test('the same set twice is drawn once, in order of finishing', () {
      final bands = phaseBands([
        set(150, 180, 300),
        set(0, 30, 120),
        set(0, 30, 120),
      ], startMs: startMs);
      expect(bands.where((b) => b.phase == lifting), const [
        PhaseBand(0, 30, lifting),
        PhaseBand(150, 180, lifting),
      ]);
    });
  });

  group('zones', () {
    void expectContiguous(List<HeartRateZone> zones, int maxHr) {
      expect(zones.map((z) => z.name), ['Z1', 'Z2', 'Z3', 'Z4', 'Z5']);
      for (var i = 0; i < zones.length; i++) {
        expect(zones[i].high, greaterThan(zones[i].low));
        expect(zones[i].high, lessThanOrEqualTo(maxHr));
        if (i > 0) expect(zones[i].low, zones[i - 1].high);
      }
    }

    test('by percentage of max', () {
      final zones = zonesForConfig(maxHr: 200);
      expectContiguous(zones, 200);
      expect(zones.first.low, 100);
      expect(zones.last.high, 200);
      expect(zones.first.label, '50-60%');
      expect(zones.last.label, '90-100%');
    });

    test('by heart-rate reserve when the resting rate is known', () {
      final zones = zonesForConfig(maxHr: 190, restingHr: 60);
      expectContiguous(zones, 190);
      expect(zones.first.low, 125); // 60 + 130 × 0.5
      expect(zones.last.high, 190);
    });

    test('a resting rate at or above max falls back to percentage', () {
      expect(
        zonesForConfig(maxHr: 150, restingHr: 160).map((z) => z.low),
        zonesForMaxHr(150).map((z) => z.low),
      );
    });
  });

  group('clampViewport', () {
    test('holds the span between the narrowest and widest window', () {
      expect(
        clampViewport(startSec: 0, spanSec: 10, domainMaxX: 1000).spanSec,
        minWindowSeconds,
      );
      expect(
        clampViewport(startSec: 0, spanSec: 99999, domainMaxX: 9999).spanSec,
        maxWindowSeconds,
      );
    });

    test(
      'starts at most three quarters of itself early, never past its data',
      () {
        expect(
          clampViewport(startSec: -50, spanSec: 600, domainMaxX: 1000).startSec,
          -50,
        );
        expect(
          clampViewport(
            startSec: -900,
            spanSec: 600,
            domainMaxX: 1000,
          ).startSec,
          -450,
        );
        final late = clampViewport(
          startSec: 5000,
          spanSec: 600,
          domainMaxX: 1000,
        );
        expect(late.startSec, 1000 - 600 * 0.05);
        expect(late.endSec, late.startSec + 600);
      },
    );
  });

  group('samplesInRange', () {
    WorkoutHeartRatePoint at(int sec, double bpm) => WorkoutHeartRatePoint(
      sampledAtMs: Int64(startMs + sec * 1000),
      bpm: bpm,
    );
    final samples = [at(0, 72), at(10, 80), at(100, 150), at(1000, 120)];

    test('the samples in the window and its margin', () {
      expect(
        samplesInRange(
          samples,
          startMs: startMs,
          minX: 60,
          maxX: 200,
          marginSec: 50,
        ).map((s) => s.bpm),
        [80, 150],
      );
    });

    test('an empty window carries on from the nearest reading each side, '
        'not the workout\'s first', () {
      expect(
        samplesInRange(
          samples,
          startMs: startMs,
          minX: 300,
          maxX: 600,
        ).map((s) => s.bpm),
        [150, 120],
      );
      // Live after a watch dropout: nothing since, so the last reading.
      expect(
        samplesInRange(
          samples,
          startMs: startMs,
          minX: 2000,
          maxX: 2600,
        ).map((s) => s.bpm),
        [120],
      );
    });
  });

  group('zoneGradient', () {
    final colors = schliftSpec.heartZones;

    /// The gradient's colour [t] of the way from its bottom to its top, as
    /// 8-bit ARGB (a blend of a colour with itself drifts in the last
    /// float bit).
    int colorAt(LinearGradient g, double t) {
      final stops = g.stops!;
      if (t <= stops.first) return g.colors.first.toARGB32();
      for (var i = 0; i + 1 < stops.length; i++) {
        if (t >= stops[i] && t < stops[i + 1]) {
          final f = (t - stops[i]) / (stops[i + 1] - stops[i]);
          return Color.lerp(g.colors[i], g.colors[i + 1], f)!.toARGB32();
        }
      }
      return g.colors.last.toARGB32();
    }

    // The chart paints the line with the gradient over the whole plot
    // (LineChartGradientArea.wholeChart), whose bottom is minY and top
    // maxY, however much of it the readings in the window cover. So a
    // reading's place in the gradient is its place on the y axis.
    double place(double bpm, double minY, double maxY) =>
        (bpm - minY) / (maxY - minY);

    for (final (name, zones) in [
      ('by max', zonesForMaxHr(200)),
      ('by reserve', zonesForConfig(maxHr: 185, restingHr: 60)),
    ]) {
      for (final (minY, maxY) in [(0.0, 200.0), (60.0, 200.0), (80.0, 220.0)]) {
        test('$name, axis $minY..$maxY: each zone gets its own colour', () {
          final g = zoneGradient(zones, minY, maxY, colors);
          for (final z in zones) {
            // Just inside each edge, and the middle.
            for (final bpm in [
              z.low + 0.5,
              (z.low + z.high) / 2,
              z.high - 0.5,
            ]) {
              if (bpm < minY || bpm > maxY) continue;
              expect(
                colorAt(g, place(bpm, minY, maxY)),
                zoneColorByName(z.name, colors).toARGB32(),
                reason: '$bpm bpm is ${z.name}',
              );
            }
          }
          // Under the first zone it is still Z1's colour, not a blend.
          final under = zones.first.low - 5.0;
          if (under > minY) {
            expect(colorAt(g, place(under, minY, maxY)), colors[0].toARGB32());
          }
        });
      }
    }

    test('the reading on the owner\'s phone: 127 in Z2 is Z2 on a 60..200 '
        'axis, whatever part of it the window\'s readings span', () {
      // Max 190: Z1 95-114, Z2 114-133 (60-70%), Z3 from 133.
      final zones = zonesForMaxHr(190);
      expect(zoneFor(127, zones)!.name, 'Z2');
      final g = zoneGradient(zones, 60, 200, colors);
      // The window's readings run 100..130 only: the zones stay where the
      // axis puts them, since the gradient spans the axis, not the line.
      for (final bpm in [100.0, 110.0, 120.0, 127.0, 130.0]) {
        expect(
          colorAt(g, place(bpm, 60, 200)),
          zoneColorByName(zoneFor(bpm, zones)!.name, colors).toARGB32(),
          reason: '$bpm bpm',
        );
      }
      expect(colorAt(g, place(127, 60, 200)), colors[1].toARGB32());
    });

    test('no zones, or an axis with no height, is one colour', () {
      expect(zoneGradient(const [], 60, 200, colors).colors.toSet(), {
        colors[0],
      });
      expect(
        zoneGradient(zonesForMaxHr(200), 200, 200, colors).colors.toSet(),
        {colors[0]},
      );
    });
  });
}
