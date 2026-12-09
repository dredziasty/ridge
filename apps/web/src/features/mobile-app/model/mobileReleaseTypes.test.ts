import assert from "node:assert/strict";
import test from "node:test";
import {
  abiHint,
  abiLabel,
  formatFileSize,
  formatReleaseDate,
} from "./mobileReleaseTypes.ts";

test("formatFileSize and ABI helpers return Polish human-readable labels", () => {
  assert.equal(formatFileSize(512), "512 B");
  assert.equal(formatFileSize(2048), "2.0 KB");
  assert.equal(formatFileSize(35 * 1024 * 1024), "35.0 MB");
  assert.ok(abiLabel("arm64-v8a").includes("arm64-v8a"));
  assert.equal(abiLabel("custom-abi"), "custom-abi");
  assert.ok(abiHint("arm64-v8a").length > 0);
  assert.equal(abiHint("custom-abi"), "");
});

test("formatReleaseDate formats valid ISO dates and preserves invalid input", () => {
  assert.ok(formatReleaseDate("2026-12-09T12:00:00Z").includes("2026"));
  assert.equal(formatReleaseDate("not-a-date"), "not-a-date");
});
