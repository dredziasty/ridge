#!/usr/bin/env python3
"""
Build a signed Android release APK for Ridge Mobile and emit SHA-256 + manifest.

Uses `--target-platform` for single-ABI builds (default `arm64-v8a`) so that the
resulting APK stays compact (~25-40 MB) and preserves the exact `versionCode`
declared in `apps/mobile/pubspec.yaml`.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MOBILE_DIR = ROOT / "apps" / "mobile"
PUBSPEC_PATH = MOBILE_DIR / "pubspec.yaml"

ABI_TO_TARGET_PLATFORM: dict[str, str | None] = {
    "arm64-v8a": "android-arm64",
    "armeabi-v7a": "android-arm",
    "x86_64": "android-x64",
    "universal": None,
}

VERSION_RE = re.compile(
    r"^\s*version\s*:\s*([0-9]+\.[0-9]+\.[0-9]+(?:-[0-9A-Za-z.-]+)?)\+([0-9]+)\s*$"
)


def parse_pubspec_version(pubspec_path: Path) -> tuple[str, int]:
    for line in pubspec_path.read_text(encoding="utf-8").splitlines():
        match = VERSION_RE.match(line)
        if match:
            version_name = match.group(1)
            version_code = int(match.group(2))
            if version_code <= 0:
                raise ValueError("versionCode in pubspec.yaml must be > 0")
            return version_name, version_code
    raise ValueError(f"Could not find `version: X.Y.Z+N` in {pubspec_path}")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        while True:
            chunk = fh.read(65536)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


def resolve_flutter_executable() -> str:
    candidates = ["flutter.bat", "flutter"] if os.name == "nt" else ["flutter"]
    for name in candidates:
        found = shutil.which(name)
        if found:
            return found
    raise FileNotFoundError(
        "Flutter CLI was not found on PATH. Install Flutter and ensure it is on PATH."
    )


def build_apk(abi: str, default_server_url: str | None) -> Path:
    flutter_exe = resolve_flutter_executable()
    cmd = [flutter_exe, "build", "apk", "--release"]
    target_platform = ABI_TO_TARGET_PLATFORM[abi]
    if target_platform is not None:
        cmd.extend(["--target-platform", target_platform])
    if default_server_url:
        cmd.append(f"--dart-define=RIDGE_DEFAULT_SERVER_URL={default_server_url}")

    print(f">> Running: {' '.join(cmd)}", flush=True)
    result = subprocess.run(cmd, cwd=MOBILE_DIR, check=False)
    if result.returncode != 0:
        raise RuntimeError(f"Flutter APK build failed with exit code {result.returncode}")

    built_apk = MOBILE_DIR / "build" / "app" / "outputs" / "flutter-apk" / "app-release.apk"
    if not built_apk.is_file():
        raise FileNotFoundError(f"Expected built APK at {built_apk}")
    return built_apk


def main() -> int:
    parser = argparse.ArgumentParser(description="Build signed Ridge Mobile release APK")
    parser.add_argument(
        "--abi",
        choices=tuple(ABI_TO_TARGET_PLATFORM.keys()),
        default="arm64-v8a",
        help="Target Android ABI (default: arm64-v8a)",
    )
    parser.add_argument(
        "--default-server-url",
        default=os.environ.get("RIDGE_DEFAULT_SERVER_URL", "").strip() or None,
        help="Optional fixed server URL baked into the APK via --dart-define (locks LoginScreen to this host)",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=MOBILE_DIR / "build" / "releases",
        help="Destination directory for versioned APK, .sha256, and manifest",
    )
    args = parser.parse_args()

    version_name, version_code = parse_pubspec_version(PUBSPEC_PATH)
    built_apk = build_apk(args.abi, args.default_server_url)

    out_dir: Path = args.output_dir.resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    file_name = f"ridge-v{version_name}+{version_code}-{args.abi}.apk"
    dest_apk = out_dir / file_name
    shutil.copy2(built_apk, dest_apk)

    digest = sha256_file(dest_apk)
    size_bytes = dest_apk.stat().st_size

    sha_path = out_dir / f"{file_name}.sha256"
    sha_path.write_text(f"{digest}  {file_name}\n", encoding="utf-8")

    manifest = {
        "platform": "android",
        "version_name": version_name,
        "version_code": version_code,
        "abi": args.abi,
        "file_name": file_name,
        "apk_path": str(dest_apk),
        "size_bytes": size_bytes,
        "sha256": digest,
        "default_server_url": args.default_server_url,
    }
    manifest_path = out_dir / "release-manifest.json"
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    size_mb = size_bytes / (1024 * 1024)
    print("")
    print(f"Built Ridge Mobile {version_name} (build {version_code}) [{args.abi}]")
    print(f"  APK:      {dest_apk} ({size_mb:.2f} MB)")
    print(f"  SHA-256:  {digest}")
    print(f"  Manifest: {manifest_path}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
