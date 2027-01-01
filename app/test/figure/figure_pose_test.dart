import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/figure/figure_data.dart';
import 'package:schlift/figure/figure_library.dart';
import 'package:schlift/figure/figure_pose.dart';

ByteData _file(String name) =>
    ByteData.sublistView(File('assets/figure/$name.bin').readAsBytesSync());

void main() {
  final body = FigureBody.read(_file('body'));
  final library = FigureLibrary.read(_file('moves'));
  FigurePose posed(String? move) =>
      FigurePose(body, library, library.read(move));

  /// Every point where the chip puts it, three numbers each.
  Float64List placed(FigurePose pose, double mix) {
    final p = body.points;
    final out = Float64List(p.length ~/ pointNumbers * 3);
    for (var o = 0, i = 0; o < p.length; o += pointNumbers, i += 3) {
      final v = [for (var c = 0; c < 3; c++) p[o + c] + p[o + 3 + c] * mix];
      for (var k = 0; k < 4; k++) {
        int byte(int at) =>
            k.isEven ? p[at].toInt() % 256 : p[at].toInt() ~/ 256;
        final joint = 4 * byte(o + 6 + k ~/ 2);
        final weight = byte(o + 8 + k ~/ 2) / 255;
        if (weight == 0) continue;
        final [x, y, z, w] = pose.turns.sublist(joint, joint + 4);
        final tx = 2 * (y * v[2] - z * v[1]);
        final ty = 2 * (z * v[0] - x * v[2]);
        final tz = 2 * (x * v[1] - y * v[0]);
        final to = [
          v[0] + w * tx + y * tz - z * ty,
          v[1] + w * ty + z * tx - x * tz,
          v[2] + w * tz + x * ty - y * tx,
        ];
        for (var c = 0; c < 3; c++) {
          out[i + c] += weight * (to[c] + pose.places[joint + c]);
        }
      }
    }
    return out;
  }

  (double, double) stands(FigurePose pose, double mix) {
    final at = placed(pose, mix);
    var low = 1e9;
    var high = -1e9;
    for (var i = 1; i < at.length; i += 3) {
      low = math.min(low, at[i]);
      high = math.max(high, at[i]);
    }
    return (low * pose.scale(mix), high * pose.scale(mix));
  }

  /// How long the longest side of a triangle is.
  double longest(List<double> Function(int point) at) {
    var most = 0.0;
    for (var i = 0; i < body.corners.length; i += 3) {
      for (var e = 0; e < 3; e++) {
        final a = at(body.corners[i + e]);
        final b = at(body.corners[i + (e + 1) % 3]);
        var sum = 0.0;
        for (var c = 0; c < 3; c++) {
          sum += (a[c] - b[c]) * (a[c] - b[c]);
        }
        most = math.max(most, sum);
      }
    }
    return math.sqrt(most);
  }

  for (final name in ['squat', 'push_up', 'chin_up', 'crunch', 'lunge']) {
    test('$name stretches nothing', () {
      final still = longest(
        (p) => body.points.sublist(p * pointNumbers, p * pointNumbers + 3),
      );
      final pose = posed(name);
      for (final (phase, mix) in [(0.0, 0.0), (0.45, 0.0), (0.45, 1.0)]) {
        pose.set(phase, mix);
        final at = placed(pose, mix);
        expect(
          longest((p) => at.sublist(3 * p, 3 * p + 3)),
          lessThan(still * 1.8),
          reason: 'at $phase, $mix',
        );
      }
    });
  }

  test('more cake is further back, and only there', () {
    final pose = posed(null)..set(0, 0);
    Float64List cloud(double cake) => (pose..cake = cake).cloudOf(
      {...library.cells['gluteus_maximus']!},
      0,
      0,
    );
    double furthest(Float64List at) =>
        [for (var i = 2; i < at.length; i += 3) at[i]].reduce(math.min);
    final drawn = furthest(cloud(0));
    expect(drawn - furthest(cloud(1)), inInclusiveRange(0.05, 0.08));
    expect(furthest(cloud(-1)) - drawn, inInclusiveRange(0.015, 0.04));
    final calves = library.cells['soleus']!.toSet();
    final before = (pose..cake = 0).cloudOf(calves, 0, 0);
    final after = (pose..cake = 1).cloudOf(calves, 0, 0);
    for (var i = 0; i < before.length; i++) {
      expect(after[i], closeTo(before[i], 1e-5));
    }
  });

  for (final mix in [0.0, 0.5, 1.0]) {
    test('it stands on the floor, as tall, at $mix', () {
      final pose = posed('squat')..set(0, mix);
      final (low, high) = stands(pose, mix);
      expect(low, closeTo(0, 0.02));
      expect(high, closeTo(1.71, 0.05));
    });
  }

  test('a muscle is looked at from where it is seen', () {
    const front = 0.0;
    const back = math.pi;
    double from(String? move, String muscle) => posed(move).seenBest(
      library.cells[muscle]!.toSet(),
      library.read(move).hardest,
      0,
      const [front, back],
    );
    expect(from(null, 'rectus_abdominis'), front);
    expect(from(null, 'latissimus_dorsi'), back);
    // Palms forward standing, against the thighs with a bar in hand.
    expect(from(null, 'flexor_digitorum_superficialis'), front);
    expect(from('romanian_deadlift', 'flexor_digitorum_superficialis'), back);
  });

  test('every move poses it, and comes round to where it began', () {
    for (final name in ['squat', 'push_up', 'chin_up', 'crunch']) {
      final pose = posed(name)..set(0, 0.3);
      final began = Float32List.fromList(pose.places);
      pose.set(0.5, 0.3);
      expect(pose.places, isNot(began));
      pose.set(0.9999, 0.3);
      for (var i = 0; i < began.length; i++) {
        expect(pose.places[i], closeTo(began[i], 0.05), reason: '$name $i');
      }
    }
  });

  test('joints and kit are where the lab that made the moves had them', () {
    final file = File('test/figure/moves_golden.json').readAsStringSync();
    final made = FigureLibrary.read(
      ByteData.sublistView(
        File('test/figure/moves_golden.bin').readAsBytesSync(),
      ),
    );
    for (final {
          'move': String move,
          'shape': int shape,
          'phase': num phase,
          'close': List<dynamic>? close,
          'view': int view,
          'tilt': int tilt,
          'joints': Map<String, dynamic> joints,
          'kit': List<dynamic> kit,
        }
        in (jsonDecode(file) as List).cast<Map<String, dynamic>>()) {
      final mix = shape.toDouble();
      final pose = FigurePose(body, made, made.read(move))
        ..set(phase.toDouble(), mix);
      final where = '$move, shape $shape, at $phase';
      expect(pose.move.view, view, reason: where);
      expect(pose.move.tilt, tilt, reason: where);
      final opens = pose.move.close;
      expect(opens == null, close == null, reason: where);
      if (opens != null && close != null) {
        for (final (i, value) in [...opens.middle, opens.half].indexed) {
          expect(value, closeTo(close[i] as num, 0.001), reason: where);
        }
      }
      for (final MapEntry(key: joint, value: at) in joints.entries) {
        final slot = body.slots.indexOf(int.parse(joint));
        if (slot < 0) continue;
        final bind = body.bind[shape].sublist(
          3 * int.parse(joint),
          3 * int.parse(joint) + 3,
        );
        final to = _turned(pose.turns, 4 * slot, bind);
        for (var c = 0; c < 3; c++) {
          expect(
            (to[c] + pose.places[4 * slot + c]) * pose.scale(mix),
            closeTo((at as List)[c] as num, 0.002),
            reason: '$where: joint $joint, $c',
          );
        }
      }
      var next = 4 * body.slots.length + 4;
      for (final (i, group) in pose.move.groups.indexed) {
        if (group.parts.isEmpty && group.rope == null) continue;
        for (var c = 0; c < 3; c++) {
          expect(
            pose.places[next + c] * pose.scale(mix),
            closeTo((kit[i] as List)[c] as num, 0.002),
            reason: '$where: kit $i, $c',
          );
        }
        next += group.rope == null ? 4 : 8;
      }
    }
  });

  test('an exercise with no move is only standing', () {
    expect(library.has('no_such_lift'), isFalse);
    final pose = posed('no_such_lift')..set(0, 0);
    final (low, high) = stands(pose, 0);
    expect(low, closeTo(0, 0.02));
    expect(high, greaterThan(1.65));
  });

  test('every move can be read, and its kit drawn', () {
    for (final key in library.keys) {
      final pose = posed(key);
      expect(pose.move.hardest, inInclusiveRange(0, 1), reason: key);
      expect(pose.turns.length, lessThanOrEqualTo(4 * 116), reason: key);
      final joints = pose.turns.length ~/ 4;
      expect(pose.kit.joints.every((j) => j < joints), isTrue, reason: key);
      expect(
        pose.kit.corners.every((c) => c < pose.kit.joints.length),
        isTrue,
        reason: key,
      );
      for (final phase in [0.0, 0.3, 0.7, 0.999]) {
        pose.set(phase, 1);
        expect(pose.places.every((v) => v.isFinite), isTrue, reason: key);
      }
    }
  });

  test('one side works in a move done a side at a time', () {
    final lab = FigureLibrary.read(
      ByteData.sublistView(
        File('test/figure/moves_golden.bin').readAsBytesSync(),
      ),
    );
    final [left, right, ...] = lab.limbs;
    expect(lab.read('single_arm_cable_row').resting, right.toSet());
    expect(lab.read('landmine_press').resting, isNotEmpty);
    expect(lab.read('ex_clean').resting, isEmpty);
    expect(left.toSet().intersection(right.toSet()), isEmpty);
  });

  test('all of a quick move is in the picture', () {
    (List<double>, List<double>) ends(Iterable<List<double>> clouds) {
      final low = List.filled(3, 1e9);
      final high = List.filled(3, -1e9);
      for (final cloud in clouds) {
        for (final (i, at) in cloud.indexed) {
          low[i % 3] = math.min(low[i % 3], at);
          high[i % 3] = math.max(high[i % 3], at);
        }
      }
      return (low, high);
    }

    for (final key in ['burpee', 'broad_jump', 'tire_flip', 'squat']) {
      final pose = posed(key);
      final (low, high) = ends([pose.cloud(pose.move.moments, 0)]);
      final (lowest, highest) = ends([
        for (var i = 0; i < 100; i++) placed(pose..set(i / 100, 0), 0),
      ]);
      for (var c = 0; c < 3; c++) {
        expect(low[c] - lowest[c], lessThan(0.08), reason: '$key $c');
        expect(highest[c] - high[c], lessThan(0.08), reason: '$key $c');
      }
    }
  });

  test('kit is whole where that costs little', () {
    for (final (key, whole) in [
      ('calf_raise', true),
      ('cable_fly', true),
      ('battle_ropes', false),
    ]) {
      final pose = posed(key);
      final cloud = pose.cloud(pose.move.moments, 0);
      double end(int c, double Function(double, double) further) =>
          [for (var i = c; i < cloud.length; i += 3) cloud[i]].reduce(further);
      final low = [for (var c = 0; c < 3; c++) end(c, math.min)];
      final high = [for (var c = 0; c < 3; c++) end(c, math.max)];
      var missed = 0.0;
      for (final moment in pose.move.moments) {
        pose.set(moment, 0);
        for (var i = 0; i < pose.kit.joints.length; i++) {
          final joint = 4 * pose.kit.joints[i];
          final at = _turned(pose.turns, joint, [
            for (var c = 0; c < 3; c++) pose.kit.places[3 * i + c],
          ]);
          for (var c = 0; c < 3; c++) {
            final place = at[c] + pose.places[joint + c] * pose.scale(0);
            missed = math.max(
              missed,
              math.max(low[c] - place, place - high[c]),
            );
          }
        }
      }
      expect(missed, whole ? lessThan(0.001) : greaterThan(0.1), reason: key);
    }
  });

  test('where a bar is fixed to the floor is in the picture', () {
    final lab = FigureLibrary.read(
      ByteData.sublistView(
        File('test/figure/moves_golden.bin').readAsBytesSync(),
      ),
    );
    final move = lab.read('landmine_press');
    final fixed = move.groups.firstWhere(
      (group) => group.parts.isNotEmpty && !group.place.moves,
    );
    final cloud = FigurePose(body, lab, move).cloud([0, 0.5], 0);
    var far = cloud[2];
    for (var i = 2; i < cloud.length; i += 3) {
      far = math.max(far, cloud[i]);
    }
    expect(far, greaterThan(fixed.place.first[2]));
  });

  test('every muscle colours pieces the body has', () {
    final cells = body.cells.toSet();
    for (final MapEntry(key: muscle, value: its) in library.cells.entries) {
      expect(its.where(cells.contains), isNotEmpty, reason: muscle);
    }
  });
}

List<double> _turned(Float32List q, int o, List<double> v) {
  final [x, y, z, w] = q.sublist(o, o + 4);
  final tx = 2 * (y * v[2] - z * v[1]);
  final ty = 2 * (z * v[0] - x * v[2]);
  final tz = 2 * (x * v[1] - y * v[0]);
  return [
    v[0] + w * tx + y * tz - z * ty,
    v[1] + w * ty + z * tx - x * tz,
    v[2] + w * tz + x * ty - y * tx,
  ];
}
