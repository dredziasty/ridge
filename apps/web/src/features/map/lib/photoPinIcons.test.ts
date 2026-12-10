import assert from "node:assert/strict";
import test from "node:test";
import { computeCoverCropRect, photoPinIconId } from "./photoPinIcons.ts";

test("computeCoverCropRect centers a square crop horizontally for landscape images", () => {
  assert.deepEqual(computeCoverCropRect(1600, 1200), {
    sx: 200,
    sy: 0,
    sSize: 1200,
  });
});

test("computeCoverCropRect centers a square crop vertically for portrait images", () => {
  assert.deepEqual(computeCoverCropRect(1200, 1600), {
    sx: 0,
    sy: 200,
    sSize: 1200,
  });
});

test("computeCoverCropRect centers a square crop for panoramic images", () => {
  assert.deepEqual(computeCoverCropRect(2400, 800), {
    sx: 800,
    sy: 0,
    sSize: 800,
  });
});

test("computeCoverCropRect returns the full image for already-square thumbnails", () => {
  assert.deepEqual(computeCoverCropRect(400, 400), {
    sx: 0,
    sy: 0,
    sSize: 400,
  });
});

test("computeCoverCropRect handles zero or negative dimensions safely", () => {
  assert.deepEqual(computeCoverCropRect(0, 400), { sx: 0, sy: 0, sSize: 0 });
  assert.deepEqual(computeCoverCropRect(400, -10), { sx: 0, sy: 0, sSize: 0 });
});

test("photoPinIconId namespaces photo ids consistently with layer expressions", () => {
  assert.equal(photoPinIconId("abc-123"), "photo-pin-abc-123");
});
