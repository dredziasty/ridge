import assert from "node:assert/strict";
import test from "node:test";
import { buildTileTransformRequest } from "./tileTransform.ts";

test("buildTileTransformRequest proxies https URLs in authenticated mode", () => {
  const transform = buildTileTransformRequest("/api/", true);
  const tileUrl = "https://outdoor.tiles.freemap.sk/12/2275/1400@2x";

  const result = transform(tileUrl);
  assert.deepEqual(result, {
    url: `/api/tiles?url=${encodeURIComponent(tileUrl)}`,
    credentials: "include",
  });
});

test("buildTileTransformRequest leaves non-https and pmtiles URLs untouched in authenticated mode", () => {
  const transform = buildTileTransformRequest("http://127.0.0.1:3001", true);

  assert.equal(transform("pmtiles:///assets/trails.pmtiles"), undefined);
  assert.equal(transform("/assets/trails.pmtiles"), undefined);
  assert.equal(transform("/demo/manifest.json"), undefined);
  assert.equal(
    transform("http://localhost:5173/assets/trails.pmtiles"),
    undefined,
  );
});

test("buildTileTransformRequest bypasses /tiles proxy in demo mode", () => {
  const transform = buildTileTransformRequest("/api", false);

  assert.equal(
    transform("https://outdoor.tiles.freemap.sk/12/2275/1400@2x"),
    undefined,
  );
  assert.equal(
    transform(
      "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/12/2275/1400.png",
    ),
    undefined,
  );
  assert.equal(
    transform("https://tile.waymarkedtrails.org/hiking/12/2275/1400.png"),
    undefined,
  );
  assert.equal(transform("pmtiles:///assets/trails.pmtiles"), undefined);
});
