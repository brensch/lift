import { test } from "node:test";
import assert from "node:assert/strict";
import {
  failureKind,
  failurePlace,
  failurePlatforms,
  failuresOf,
  failureVersions,
} from "../src/lib/failures.ts";

const failure = (appVersion: string, expected = false) => ({ appVersion, expected });

test("failureVersions lists each version once, in the server's order", () => {
  const failures = [failure("26.52.10"), failure("26.52.10"), failure("26.52.9")];
  assert.deepEqual(failureVersions(failures), ["26.52.10", "26.52.9"]);
  assert.deepEqual(failureVersions([]), []);
});

test("failuresOf keeps one version's, the expected ones only when asked for", () => {
  const real = failure("2");
  const expected = failure("2", true);
  const failures = [real, expected, failure("1")];
  assert.deepEqual(failuresOf(failures, "2", false), [real]);
  assert.deepEqual(failuresOf(failures, "2", true), [real, expected]);
});

test("a failure's error, place and phones read as words", () => {
  assert.equal(failureKind("PlatformException:invalid_sound"), "PlatformException: invalid_sound");
  assert.equal(failureKind(""), "–");
  assert.equal(failurePlace({ file: "services/a.dart", line: 12 }), "services/a.dart:12");
  assert.equal(failurePlace({ file: "", line: 0 }), "");
  assert.equal(failurePlatforms(["android", "ios", ""]), "Android, iPhone, unknown");
});
