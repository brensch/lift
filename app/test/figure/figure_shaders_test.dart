import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// How often [what] is in [all].
int _times(Uint8List all, List<int> what) {
  var found = 0;
  for (var i = 0; i + what.length <= all.length; i++) {
    var same = 0;
    while (same < what.length && all[i + same] == what[same]) {
      same++;
    }
    if (same == what.length) found++;
  }
  return found;
}

void main() {
  test('every shader is there for an iPhone and for both Android paths', () {
    final bundle = File('assets/figure/figure.shaderbundle').readAsBytesSync();
    final sources = Directory('shaders/figure').listSync().length;
    // Metal twice: an iPhone's and a Mac's (a simulator takes the first).
    expect(_times(bundle, 'using namespace metal;'.codeUnits), 2 * sources);
    expect(_times(bundle, '#version 100\n'.codeUnits), sources);
    // SPIR-V's first word, for Vulkan.
    expect(_times(bundle, [0x03, 0x02, 0x23, 0x07]), sources);
  });
}
