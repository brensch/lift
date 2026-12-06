"""Reads and writes the few watch messages the Wear rig needs, in base64.

The rig's relay (scripts/wear-rig.sh) carries the phone's and the watch's
messages as base64 protobuf. This turns the ones it looks at into JSON and
builds the watch's end-of-workout intent, with no protobuf library: the
fields are few and their numbers are in proto/workout/v1/wearable.proto.

    wear_rig_proto.py snapshot <base64>       WearWorkoutSnapshot as JSON
    wear_rig_proto.py sensor-batch <base64>   WearSensorBatch as JSON
    wear_rig_proto.py end-intent <workout id> <ended at ms>
                                              WearIntent{end_workout} as base64
"""

import base64
import json
import struct
import sys
import uuid

STATES = {
    0: "UNSPECIFIED",
    1: "ALL_DONE",
    3: "RESTING",
    5: "READY",
    6: "YAPPING",
    7: "LIFTING",
}


def varint(data: bytes, at: int) -> tuple[int, int]:
    """The varint at `at`, and where the next field starts."""
    value = 0
    shift = 0
    while True:
        byte = data[at]
        at += 1
        value |= (byte & 0x7F) << shift
        if byte < 0x80:
            return value, at
        shift += 7


def fields(data: bytes) -> list[tuple[int, int, object]]:
    """Every (number, wire type, value) of a message, in order."""
    out = []
    at = 0
    while at < len(data):
        key, at = varint(data, at)
        number, wire = key >> 3, key & 7
        if wire == 0:
            value, at = varint(data, at)
        elif wire == 1:
            value = data[at : at + 8]
            at += 8
        elif wire == 2:
            size, at = varint(data, at)
            value = data[at : at + size]
            at += size
        elif wire == 5:
            value = data[at : at + 4]
            at += 4
        else:
            raise ValueError(f"wire type {wire} at field {number}")
        out.append((number, wire, value))
    return out


def snapshot(encoded: str) -> dict:
    out: dict = {"workout_id": "", "state": STATES[0]}
    names = {
        2: "emitted_at_ms",
        25: "workout_started_at_ms",
        26: "rest_until_ms",
        27: "lifting_started_at_ms",
        28: "last_set_ended_at_ms",
        29: "wire_version",
    }
    actions = 0
    for number, _, value in fields(decode(encoded)):
        if number == 1:
            out["workout_id"] = value.decode()
        elif number == 3:
            out["state"] = STATES.get(value, str(value))
        elif number == 11:
            actions += 1
        elif number in names:
            out[names[number]] = value
    out["actions"] = actions
    return out


def sensor_batch(encoded: str) -> dict:
    out: dict = {"batch_id": "", "workout_id": "", "samples": []}
    for number, _, value in fields(decode(encoded)):
        if number == 1:
            out["batch_id"] = value.decode()
        elif number == 2:
            out["workout_id"] = value.decode()
        elif number == 3:
            point = dict.fromkeys(("sampled_at_ms", "bpm"), 0)
            for n, _, v in fields(value):
                if n == 1:
                    point["sampled_at_ms"] = v
                elif n == 2:
                    point["bpm"] = round(struct.unpack("<f", v)[0], 1)
            out["samples"].append([point["sampled_at_ms"], point["bpm"]])
    return out


def key(number: int, wire: int) -> bytes:
    return encode_varint(number << 3 | wire)


def encode_varint(value: int) -> bytes:
    out = bytearray()
    while True:
        byte = value & 0x7F
        value >>= 7
        if value:
            out.append(byte | 0x80)
        else:
            out.append(byte)
            return bytes(out)


def text(number: int, value: str) -> bytes:
    raw = value.encode()
    return key(number, 2) + encode_varint(len(raw)) + raw


def end_intent(workout_id: str, ended_at_ms: int) -> str:
    end = text(1, workout_id) + key(2, 0) + encode_varint(ended_at_ms)
    intent = text(1, str(uuid.uuid4())) + key(13, 2) + encode_varint(len(end)) + end
    return base64.b64encode(intent).decode()


def decode(encoded: str) -> bytes:
    return b"" if encoded == "-" else base64.b64decode(encoded)


def main(args: list[str]) -> int:
    if len(args) == 2 and args[0] == "snapshot":
        print(json.dumps(snapshot(args[1])))
    elif len(args) == 2 and args[0] == "sensor-batch":
        print(json.dumps(sensor_batch(args[1])))
    elif len(args) == 3 and args[0] == "end-intent":
        print(end_intent(args[1], int(args[2])))
    else:
        print(__doc__, file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
