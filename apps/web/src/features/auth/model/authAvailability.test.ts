import assert from "node:assert/strict";
import test from "node:test";
import { isAuthEndpointDisabledError } from "./authAvailability.ts";

test("isAuthEndpointDisabledError detects HTTP 404 and 405 responses", () => {
  assert.equal(isAuthEndpointDisabledError({ status: 404, message: "Not Found" }), true);
  assert.equal(isAuthEndpointDisabledError({ status: 405, message: "Method Not Allowed" }), true);
});

test("isAuthEndpointDisabledError ignores transient failures and non-object errors", () => {
  assert.equal(isAuthEndpointDisabledError({ status: 401 }), false);
  assert.equal(isAuthEndpointDisabledError({ status: 500 }), false);
  assert.equal(isAuthEndpointDisabledError({ status: 502 }), false);
  assert.equal(isAuthEndpointDisabledError(new TypeError("Failed to fetch")), false);
  assert.equal(isAuthEndpointDisabledError(null), false);
  assert.equal(isAuthEndpointDisabledError(undefined), false);
  assert.equal(isAuthEndpointDisabledError("404"), false);
});
