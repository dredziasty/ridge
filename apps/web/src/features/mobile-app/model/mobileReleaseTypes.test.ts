import assert from "node:assert/strict";
import test from "node:test";
import {
  abiHint,
  abiLabel,
  formatFileSize,
  parseApkFilenameHint,
} from "./mobileReleaseTypes.ts";

test("parseApkFilenameHint parses standardized Ridge APK filenames", () => {
  assert.deepEqual(parseApkFilenameHint("ridge-v1.4.2+12-arm64-v8a.apk"), {
    versionName: "1.4.2",
    versionCode: 12,
    abi: "arm64-v8a",
  });
  assert.deepEqual(parseApkFilenameHint("ridge-1.0.0-beta.1+3-universal.apk"), {
    versionName: "1.0.0-beta.1",
    versionCode: 3,
    abi: "universal",
  });
  assert.deepEqual(parseApkFilenameHint("app-armeabi-v7a-release.apk"), {
    versionName: null,
    versionCode: null,
    abi: "armeabi-v7a",
  });
  assert.deepEqual(parseApkFilenameHint("release.apk"), {
    versionName: null,
    versionCode: null,
    abi: null,
  });
});

test("formatFileSize and ABI helpers return Polish human-readable labels", () => {
  assert.equal(formatFileSize(512), "512 B");
  assert.equal(formatFileSize(35 * 1024 * 1024), "35.0 MB");
  assert.ok(abiLabel("arm64-v8a").includes("arm64-v8a"));
  assert.ok(abiHint("arm64-v8a").length > 0);
});
