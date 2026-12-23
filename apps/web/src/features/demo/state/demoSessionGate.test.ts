import assert from "node:assert/strict";
import test from "node:test";
import {
  DemoSessionCancelledError,
  DemoSessionGateController,
} from "./demoSessionGate.ts";

test("Turnstile gate opens lazily, coalesces concurrent waiters, and caches session until expiry", async () => {
  let nowSec = 1_700_000_000;
  const gate = new DemoSessionGateController(() => nowSec);

  assert.equal(gate.hasValidSession(), false);
  assert.equal(gate.getSnapshot().modalOpen, false);

  const p1 = gate.ensureVerified("routing");
  const p2 = gate.ensureVerified("terrain");
  assert.equal(gate.getSnapshot().modalOpen, true);
  assert.equal(gate.getSnapshot().reason, "routing");

  const ok = await gate.submitToken("cf-token-123", async () => ({
    expiresAt: nowSec + 3600,
    expiresInSecs: 3600,
  }));
  assert.equal(ok, true);
  await Promise.all([p1, p2]);

  assert.equal(gate.getSnapshot().modalOpen, false);
  assert.equal(gate.hasValidSession(), true);

  // Subsequent calls pass immediately without reopening the modal.
  await gate.ensureVerified("terrain");
  assert.equal(gate.getSnapshot().modalOpen, false);

  // Advance clock into expiry skew window -> gate requires re-verification.
  nowSec += 3590;
  assert.equal(gate.hasValidSession(), false);
  const p3 = gate.ensureVerified("terrain");
  assert.equal(gate.getSnapshot().modalOpen, true);
  assert.equal(gate.getSnapshot().reason, "terrain");
  gate.cancel();
  await assert.rejects(p3, DemoSessionCancelledError);
});

test("Turnstile gate surfaces submission errors and allows retry without dropping waiters", async () => {
  const gate = new DemoSessionGateController(() => 1_700_000_000);
  const waiter = gate.ensureVerified("terrain");

  const failed = await gate.submitToken("bad-token", async () => {
    throw new Error("Bot verification failed");
  });
  assert.equal(failed, false);
  assert.equal(gate.getSnapshot().modalOpen, true);
  assert.equal(gate.getSnapshot().error, "Bot verification failed");

  const succeeded = await gate.submitToken("good-token", async () => ({
    expiresAt: 1_700_003_600,
    expiresInSecs: 3600,
  }));
  assert.equal(succeeded, true);
  await waiter;
  assert.equal(gate.getSnapshot().modalOpen, false);
  assert.equal(gate.getSnapshot().error, null);
});

test("Aborting the only waiter closes the Turnstile modal cleanly", async () => {
  const gate = new DemoSessionGateController(() => 1_700_000_000);
  const ac = new AbortController();
  const waiter = gate.ensureVerified("routing", ac.signal);
  assert.equal(gate.getSnapshot().modalOpen, true);

  ac.abort();
  await assert.rejects(waiter, /Aborted/);
  assert.equal(gate.getSnapshot().modalOpen, false);
});
