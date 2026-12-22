/// Events as the server packs them, for a test to hand the core.
library;

import 'package:fixnum/fixnum.dart';
import 'package:schlift/gen/workout/v1/events.pb.dart';

/// [events] as the server packs them: an `EventBatch` in a zstd frame,
/// here with its blocks stored uncompressed (which any zstd decoder reads).
List<int> packed(List<Event> events) {
  final batch = EventBatch(events: events).writeToBuffer();
  const block = 1 << 17;
  // Magic number; no content size, checksum or dictionary; a 128 KiB window.
  final out = <int>[0x28, 0xB5, 0x2F, 0xFD, 0x00, 0x38];
  for (var at = 0; at < batch.length; at += block) {
    final end = at + block < batch.length ? at + block : batch.length;
    final header = (end - at) << 3 | (end == batch.length ? 1 : 0);
    out
      ..addAll([header & 0xFF, header >> 8 & 0xFF, header >> 16 & 0xFF])
      ..addAll(batch.sublist(at, end));
  }
  return out;
}

/// An event placed at [seq], its fact as proto3 JSON (`{'changeProposed':
/// {...}}`, each oneof by its member's name).
Event event(int seq, String id, int atMs, Map<String, Object> fact) => Event(
  seq: Int64(seq),
  id: id,
  atMs: Int64(atMs),
  fact: Fact()..mergeFromProto3Json(fact),
);

/// An event of a kind no app knows yet: its fact a field past every kind.
Event later(int seq, String id) => Event(
  seq: Int64(seq),
  id: id,
  atMs: Int64.ZERO,
  // Field 1000, length-delimited, empty.
  fact: Fact.fromBuffer([0xC2, 0x3E, 0x00]),
);
