#!/usr/bin/env python3
"""
Stream-upload a built Android release APK to a self-hosted Ridge server.

Uses Python standard library only (`http.client`) and streams the APK in 64 KiB
chunks so large binaries never spike memory usage. Authenticates via
`X-Ridge-Release-Token` (recommended for CLI/automation) or `Authorization: Bearer`.
"""

from __future__ import annotations

import argparse
import hashlib
import http.client
import json
import os
import ssl
import sys
import urllib.parse
import uuid
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_MANIFEST = ROOT / "apps" / "mobile" / "build" / "releases" / "release-manifest.json"
CHUNK_SIZE = 65536


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as fh:
        while True:
            chunk = fh.read(CHUNK_SIZE)
            if not chunk:
                break
            digest.update(chunk)
    return digest.hexdigest()


def resolve_endpoint(server: str, attach_release_id: str | None) -> urllib.parse.ParseResult:
    base = server.strip().rstrip("/")
    if not base.startswith(("http://", "https://")):
        raise ValueError("Server URL must start with http:// or https://")
    api_base = base if base.endswith("/api") else f"{base}/api"
    if attach_release_id:
        full = f"{api_base}/admin/mobile/releases/{attach_release_id}/artifacts"
    else:
        full = f"{api_base}/admin/mobile/releases"
    return urllib.parse.urlparse(full)


def build_multipart_parts(
    boundary: str,
    fields: list[tuple[str, str]],
    file_field_name: str,
    file_name: str,
) -> tuple[bytes, bytes]:
    head = bytearray()
    for name, value in fields:
        head.extend(f"--{boundary}\r\n".encode("utf-8"))
        head.extend(
            f'Content-Disposition: form-data; name="{name}"\r\n\r\n'.encode("utf-8")
        )
        head.extend(value.encode("utf-8"))
        head.extend(b"\r\n")

    safe_file_name = file_name.replace('"', "_")
    head.extend(f"--{boundary}\r\n".encode("utf-8"))
    head.extend(
        (
            f'Content-Disposition: form-data; name="{file_field_name}"; '
            f'filename="{safe_file_name}"\r\n'
        ).encode("utf-8")
    )
    head.extend(b"Content-Type: application/vnd.android.package-archive\r\n\r\n")

    tail = f"\r\n--{boundary}--\r\n".encode("utf-8")
    return bytes(head), tail


def stream_upload(
    parsed_url: urllib.parse.ParseResult,
    fields: list[tuple[str, str]],
    apk_path: Path,
    auth_headers: dict[str, str],
) -> tuple[int, str]:
    boundary = f"ridge-release-{uuid.uuid4().hex}"
    head, tail = build_multipart_parts(boundary, fields, "file", apk_path.name)
    file_size = apk_path.stat().st_size
    total_len = len(head) + file_size + len(tail)

    host = parsed_url.hostname
    if not host:
        raise ValueError(f"Invalid server URL: {parsed_url.geturl()}")
    port = parsed_url.port or (443 if parsed_url.scheme == "https" else 80)
    path = parsed_url.path + (f"?{parsed_url.query}" if parsed_url.query else "")

    if parsed_url.scheme == "https":
        conn: http.client.HTTPConnection = http.client.HTTPSConnection(
            host, port, timeout=600, context=ssl.create_default_context()
        )
    else:
        conn = http.client.HTTPConnection(host, port, timeout=600)

    try:
        conn.putrequest("POST", path)
        conn.putheader("Content-Type", f"multipart/form-data; boundary={boundary}")
        conn.putheader("Content-Length", str(total_len))
        conn.putheader("Accept", "application/json")
        for key, value in auth_headers.items():
            conn.putheader(key, value)
        conn.endheaders()

        conn.send(head)
        sent = 0
        with apk_path.open("rb") as fh:
            while True:
                chunk = fh.read(CHUNK_SIZE)
                if not chunk:
                    break
                conn.send(chunk)
                sent += len(chunk)
        conn.send(tail)

        resp = conn.getresponse()
        body = resp.read().decode("utf-8", errors="replace")
        return resp.status, body
    finally:
        conn.close()


def main() -> int:
    parser = argparse.ArgumentParser(description="Publish a built Ridge Mobile APK")
    parser.add_argument(
        "--server",
        required=True,
        help="Ridge server base URL (e.g. https://ridge.example.com or http://127.0.0.1:8080)",
    )
    parser.add_argument(
        "--manifest",
        type=Path,
        default=DEFAULT_MANIFEST,
        help="Path to release-manifest.json produced by build-mobile-release.py",
    )
    parser.add_argument("--apk", type=Path, help="Override APK file path")
    parser.add_argument("--version-name", help="Override version_name (e.g. 1.0.0)")
    parser.add_argument("--version-code", type=int, help="Override version_code (e.g. 1)")
    parser.add_argument("--abi", help="Override ABI (arm64-v8a, armeabi-v7a, x86_64, universal)")
    parser.add_argument("--changelog", default="", help="Release notes text")
    parser.add_argument("--changelog-file", type=Path, help="Read release notes from UTF-8 file")
    parser.add_argument(
        "--attach-release-id",
        help="Attach an extra ABI artifact to an existing release UUID",
    )
    parser.add_argument(
        "--release-token",
        default=os.environ.get("RIDGE_RELEASE_UPLOAD_TOKEN", "").strip() or None,
        help="Upload token sent in X-Ridge-Release-Token (or env RIDGE_RELEASE_UPLOAD_TOKEN)",
    )
    parser.add_argument(
        "--bearer-token",
        default=os.environ.get("RIDGE_BEARER_TOKEN", "").strip() or None,
        help="Admin session token sent in Authorization: Bearer (or env RIDGE_BEARER_TOKEN)",
    )
    args = parser.parse_args()

    manifest: dict[str, object] = {}
    if args.apk is None:
        if not args.manifest.is_file():
            raise FileNotFoundError(
                f"Release manifest not found at {args.manifest}. Run `just build-mobile` first or pass --apk."
            )
        manifest = json.loads(args.manifest.read_text(encoding="utf-8"))

    apk_path = (args.apk or Path(str(manifest["apk_path"]))).resolve()
    if not apk_path.is_file():
        raise FileNotFoundError(f"APK file not found: {apk_path}")

    version_name = args.version_name or str(manifest.get("version_name", "")).strip()
    version_code = args.version_code or int(manifest.get("version_code", 0) or 0)
    abi = args.abi or str(manifest.get("abi", "arm64-v8a")).strip()

    changelog = args.changelog
    if args.changelog_file:
        changelog = args.changelog_file.read_text(encoding="utf-8")

    auth_headers: dict[str, str] = {}
    if args.release_token:
        auth_headers["X-Ridge-Release-Token"] = args.release_token
    elif args.bearer_token:
        auth_headers["Authorization"] = f"Bearer {args.bearer_token}"
    else:
        raise ValueError(
            "Provide --release-token (or RIDGE_RELEASE_UPLOAD_TOKEN) or --bearer-token (or RIDGE_BEARER_TOKEN)."
        )

    local_sha256 = sha256_file(apk_path)
    fields: list[tuple[str, str]] = [
        ("abi", abi),
        ("sha256", local_sha256),
    ]
    if not args.attach_release_id:
        if not version_name or version_code <= 0:
            raise ValueError("Both --version-name and positive --version-code are required.")
        fields.extend(
            [
                ("platform", "android"),
                ("version_name", version_name),
                ("version_code", str(version_code)),
                ("changelog", changelog),
            ]
        )

    endpoint = resolve_endpoint(args.server, args.attach_release_id)
    size_mb = apk_path.stat().st_size / (1024 * 1024)
    print(f">> Uploading {apk_path.name} ({size_mb:.2f} MB) -> {endpoint.geturl()}", flush=True)

    status, body = stream_upload(endpoint, fields, apk_path, auth_headers)
    if status not in (200, 201):
        raise RuntimeError(f"Upload failed with HTTP {status}: {body}")

    payload = json.loads(body)
    artifacts = payload.get("artifacts", [])
    matching = [a for a in artifacts if a.get("abi") == abi]
    if matching and matching[0].get("sha256") != local_sha256:
        raise RuntimeError("Server returned SHA-256 mismatch after upload!")

    print(
        f"Published release {payload.get('id')} — "
        f"v{payload.get('version_name')} (build {payload.get('version_code')}) [{abi}]"
    )
    print(f"  SHA-256 verified: {local_sha256}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        raise SystemExit(1)
