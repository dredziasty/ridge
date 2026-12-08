import assert from "node:assert/strict";
import test from "node:test";
import {
  injectTraceHeaders,
  normalizeApiPath,
  normalizeRouteBucket,
  registerTelemetryHooks,
  withSpan,
} from "./hooks.ts";

test("normalizeRouteBucket maps paths into low-cardinality buckets", () => {
  assert.equal(normalizeRouteBucket("/"), "map");
  assert.equal(normalizeRouteBucket("/routes/0195a-123/studio"), "studio");
  assert.equal(normalizeRouteBucket("/admin/users"), "admin");
  assert.equal(normalizeRouteBucket("/login"), "auth");
  assert.equal(normalizeRouteBucket("/about"), "other");
});

test("normalizeApiPath strips query strings and replaces UUIDs", () => {
  assert.equal(
    normalizeApiPath(
      "/routes/0195a1b2-c3d4-7e5f-8a9b-0c1d2e3f4a5b/photos/0195a1b2-c3d4-7e5f-8a9b-0c1d2e3f4a5c/thumb?v=2",
    ),
    "/routes/{id}/photos/{id}/thumb",
  );
  assert.equal(normalizeApiPath("/tiles/12/2345/1234"), "/tiles/{n}/{n}/{n}");
});

test("withSpan and injectTraceHeaders act as zero-overhead no-ops when unregistered", async () => {
  registerTelemetryHooks(null);
  const headers = new Headers();
  injectTraceHeaders(headers);
  assert.equal(headers.has("traceparent"), false);

  const result = await withSpan("test.op", { a: 1 }, async (span) => {
    span.setAttribute("ok", true);
    return 42;
  });
  assert.equal(result, 42);
});
