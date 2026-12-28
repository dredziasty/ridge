import assert from "node:assert/strict";
import test from "node:test";
import {
  isDropEventHandled,
  resolveJournalDrop,
  resolveMapDrop,
  type DropFileLike,
} from "./photoDrop.ts";

function fakeFile(name: string, type: string): DropFileLike {
  return { name, type };
}

test("nested RouteJournalTab drop consumes the event so bubbled MapPage drop does not duplicate photos", () => {
  const dropEvent = new Event("drop", { bubbles: true, cancelable: true });
  const dropped = [
    fakeFile("IMG_001.JPG", "image/jpeg"),
    fakeFile("IMG_002.png", "image/png"),
    fakeFile("IMG_003.webp", "image/webp"),
  ];

  const journalFiles = resolveJournalDrop(dropEvent, dropped, true);
  assert.deepEqual(journalFiles, dropped);
  assert.equal(isDropEventHandled(dropEvent), true);

  // Same event bubbles up to MapPage's <main ondrop>.
  const mapAction = resolveMapDrop(dropEvent, dropped, true);
  assert.deepEqual(mapAction, { kind: "none" });
});

test("direct MapPage drop outside RouteJournalTab enqueues supported image files once", () => {
  const dropEvent = new Event("drop", { bubbles: true, cancelable: true });
  const dropped = [
    fakeFile("peak.jpg", "image/jpeg"),
    fakeFile("notes.txt", "text/plain"),
    fakeFile("ridge.WEBP", ""),
  ];

  const first = resolveMapDrop(dropEvent, dropped, true);
  assert.deepEqual(first, {
    kind: "photos",
    files: [dropped[0], dropped[2]],
  });

  // Re-dispatching or re-handling the same event is a no-op.
  assert.deepEqual(resolveMapDrop(dropEvent, dropped, true), { kind: "none" });
});

test("dropping a GPX file onto RouteJournalTab falls through to MapPage GPX import", () => {
  const dropEvent = new Event("drop", { bubbles: true, cancelable: true });
  const dropped = [fakeFile("rysy-2026.gpx", "application/gpx+xml")];

  assert.equal(resolveJournalDrop(dropEvent, dropped, true), null);
  assert.equal(isDropEventHandled(dropEvent), false);

  const mapAction = resolveMapDrop(dropEvent, dropped, true);
  assert.deepEqual(mapAction, { kind: "gpx", file: dropped[0] });
});

test("dropping unsupported non-GPX files onto RouteJournalTab is handled once for validation feedback", () => {
  const dropEvent = new Event("drop", { bubbles: true, cancelable: true });
  const dropped = [fakeFile("photo.heic", "image/heic")];

  const journalFiles = resolveJournalDrop(dropEvent, dropped, true);
  assert.deepEqual(journalFiles, dropped);
  assert.deepEqual(resolveMapDrop(dropEvent, dropped, true), { kind: "none" });
});

test("read-only or inactive routes ignore photo drops while still importing GPX files", () => {
  const photoDrop = new Event("drop");
  const photoFiles = [fakeFile("a.jpg", "image/jpeg")];
  assert.equal(resolveJournalDrop(photoDrop, photoFiles, false), null);
  assert.deepEqual(resolveMapDrop(photoDrop, photoFiles, false), {
    kind: "none",
  });

  const gpxDrop = new Event("drop");
  const gpxFiles = [fakeFile("tatry.gpx", "")];
  assert.deepEqual(resolveMapDrop(gpxDrop, gpxFiles, false), {
    kind: "gpx",
    file: gpxFiles[0],
  });
});

test("separate drop events are tracked independently", () => {
  const firstEvent = new Event("drop");
  const secondEvent = new Event("drop");
  const file = [fakeFile("same.jpg", "image/jpeg")];

  assert.deepEqual(resolveJournalDrop(firstEvent, file, true), file);
  assert.deepEqual(resolveJournalDrop(secondEvent, file, true), file);
});
