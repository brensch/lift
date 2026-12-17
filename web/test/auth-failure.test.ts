import { test } from "node:test";
import assert from "node:assert/strict";
import { CeremonyError, failureReason, reportingFailure } from "../src/lib/auth-failure.ts";

test("a browser's error becomes one of the server's reasons", () => {
  const reason = (name: string) => failureReason(new DOMException("secret words", name));
  assert.equal(reason("NotAllowedError"), "CANCELLED");
  assert.equal(reason("AbortError"), "CANCELLED");
  assert.equal(reason("TimeoutError"), "TIMEOUT");
  assert.equal(reason("NotSupportedError"), "UNSUPPORTED");
  assert.equal(reason("SecurityError"), "PLATFORM_ERROR");
  assert.equal(failureReason(new CeremonyError("none", "NO_CREDENTIAL")), "NO_CREDENTIAL");
  assert.equal(failureReason(new TypeError("bug")), "OTHER");
});

test("a failed ceremony is reported once and fails as it did", async () => {
  const reports: string[] = [];
  const failed = new DOMException("no", "NotAllowedError");
  await assert.rejects(
    reportingFailure(
      async (reason) => reports.push(reason),
      () => Promise.reject(failed),
    ),
    (err) => err === failed,
  );
  assert.deepEqual(reports, ["CANCELLED"]);
});

test("a report that fails or never lands changes nothing", async () => {
  const failed = new DOMException("no", "NotAllowedError");
  for (const report of [
    () => Promise.reject(new Error("offline")),
    () => new Promise<never>(() => {}),
  ]) {
    await assert.rejects(
      reportingFailure(report, () => Promise.reject(failed)),
      (err) => err === failed,
    );
  }
});

test("a ceremony that works reports nothing", async () => {
  const reports: string[] = [];
  const done = await reportingFailure(
    async (reason) => reports.push(reason),
    () => Promise.resolve("passkey"),
  );
  assert.equal(done, "passkey");
  assert.deepEqual(reports, []);
});
