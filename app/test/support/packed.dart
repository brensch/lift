/// Events as the server packs them, for a test to hand the core.
library;

import 'dart:convert';

/// [events] as the server packs them: a JSON array in a zstd frame, here
/// with its blocks stored uncompressed (which any zstd decoder reads).
List<int> packed(List<Map<String, Object>> events) {
  final json = utf8.encode(jsonEncode(events));
  const block = 1 << 17;
  // Magic number; no content size, checksum or dictionary; a 128 KiB window.
  final out = <int>[0x28, 0xB5, 0x2F, 0xFD, 0x00, 0x38];
  for (var at = 0; at < json.length; at += block) {
    final end = at + block < json.length ? at + block : json.length;
    final header = (end - at) << 3 | (end == json.length ? 1 : 0);
    out
      ..addAll([header & 0xFF, header >> 8 & 0xFF, header >> 16 & 0xFF])
      ..addAll(json.sublist(at, end));
  }
  return out;
}
