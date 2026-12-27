import { beforeEach, test } from "node:test";
import assert from "node:assert/strict";
import { pageCode } from "../src/lib/page-code.ts";

let reloads = 0;
beforeEach(() => {
  reloads = 0;
  const kept = new Map<string, string>();
  Object.assign(globalThis, {
    sessionStorage: {
      getItem: (key: string) => kept.get(key) ?? null,
      setItem: (key: string, value: string) => kept.set(key, value),
    },
    window: { location: { reload: () => reloads++ } },
  });
});

/** What `code` has come to once everything already due has run. */
const outcome = (code: Promise<unknown>) =>
  Promise.race([
    code.then(
      () => "came",
      () => "failed",
    ),
    new Promise((done) => setTimeout(done, 5, "waiting")),
  ]);

test("code that comes is handed over, and nothing reloads", async () => {
  assert.equal(await pageCode(Promise.resolve("page")), "page");
  assert.equal(reloads, 0);
});

test("code that can't be fetched loads the page again, once", async () => {
  assert.equal(await outcome(pageCode(Promise.reject(new Error("gone")))), "waiting");
  assert.equal(reloads, 1);
  assert.equal(await outcome(pageCode(Promise.reject(new Error("gone")))), "failed");
  assert.equal(reloads, 1);
});
