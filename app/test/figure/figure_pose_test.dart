import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/figure/figure_data.dart';
import 'package:schlift/figure/figure_pose.dart';

ByteData _file(String name) =>
    ByteData.sublistView(File('assets/figure/$name.bin').readAsBytesSync());

void main() {
  final body = FigureBody.read(_file('body'));

  /// Every point where the chip puts it, three numbers each.
  Float64List placed(FigurePose pose, double mix) {
    final p = body.points;
    final out = Float64List(p.length ~/ pointNumbers * 3);
    for (var o = 0, i = 0; o < p.length; o += pointNumbers, i += 3) {
      final v = [for (var c = 0; c < 3; c++) p[o + c] + p[o + 3 + c] * mix];
      for (var k = 0; k < 4; k++) {
        int byte(int at) =>
            k.isEven ? p[at].toInt() % 256 : p[at].toInt() ~/ 256;
        final joint = 4 * byte(o + 9 + k ~/ 2);
        final weight = byte(o + 11 + k ~/ 2) / 255;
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

  for (final name in ['squat', 'push_up', 'chin_up', 'crunch', 'side_bend']) {
    test('$name stretches nothing', () {
      final still = longest(
        (p) => body.points.sublist(p * pointNumbers, p * pointNumbers + 3),
      );
      final pose = FigurePose(body, FigureMove.read(_file(name), body));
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

  for (final mix in [0.0, 0.5, 1.0]) {
    test('it stands on the floor, as tall, at $mix', () {
      final pose = FigurePose(body, FigureMove.read(_file('squat'), body))
        ..set(0, mix);
      final (low, high) = stands(pose, mix);
      expect(low, closeTo(0, 0.02));
      expect(high, closeTo(1.71, 0.05));
    });
  }

  test('every move poses it, and comes round to where it began', () {
    for (final name in ['squat', 'push_up', 'chin_up', 'crunch']) {
      final pose = FigurePose(body, FigureMove.read(_file(name), body))
        ..set(0, 0.3);
      final began = Float32List.fromList(pose.places);
      pose.set(0.5, 0.3);
      expect(pose.places, isNot(began));
      pose.set(0.9999, 0.3);
      for (var i = 0; i < began.length; i++) {
        expect(pose.places[i], closeTo(began[i], 0.05), reason: '$name $i');
      }
    }
  });
}
