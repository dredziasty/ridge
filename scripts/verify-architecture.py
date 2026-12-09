#!/usr/bin/env python3
"""
Automated architectural verifier for the Ridge monorepo.

Checks invariants derived from the architectural audit and AGENTS.md:
  1. Circular dependencies (Rust apps/server, crates/*; TS/Svelte apps/web; Dart apps/mobile)
  2. Direct SQL queries outside repo.rs / repo/ in apps/server (ridge-tools allowed)
  3. Transport/HTTP (axum::, StatusCode, HeaderMap, etc.) leakage in services, repos, dem, crypto
  4. Cross-domain repo imports (e.g. pub mod repo / importing another domain's repo)
  5. DB entities (#[derive(FromRow)]) combined with serde Serialize/Deserialize
  6. Direct fetch()/apiFetch() in .svelte components or *.svelte.ts stores, and alert() in stores
  7. Pure UI boundary violation (imports out of ui/ into features/state/api/router) & raw <button> outside shared/ui primitives
  8. Mobile (apps/mobile/lib/) pure shared/ui boundary & ban on direct Dio/http/Drift in screens/ and widgets/
  9. Known dead template files (Counter.svelte, starter assets, ridge-core/src/map/camera.rs)
 10. Production file size budgets (>350 LOC in apps/*, >450 LOC in crates/*; excluding test files, generated Dart, & wasm)
 11. Raw sqlx::Error exposure in apps/server/src/error.rs HTTP 500 body
 12. Inline tests inside production source files (tests must live in separate files)

Usage:
  python scripts/verify-architecture.py --report     # Full report (always exits 0)
  python scripts/verify-architecture.py --strict     # Exits 1 if ANY violation exists
  python scripts/verify-architecture.py --check cycles,sql,transport  # Check specific gates (exits 1 on failure)
"""

from __future__ import annotations

import argparse
import collections
import os
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

APP_MAX_PROD_LOC = 350
CRATE_MAX_PROD_LOC = 450


def strip_rust_tests(text: str) -> str:
    idx = text.find("#[cfg(test)]")
    return text[:idx] if idx != -1 else text


def count_non_empty_or_total_lines(text: str) -> int:
    return len(text.splitlines())


def find_cycles(edges: dict[str, set[str]]) -> list[tuple[str, ...]]:
    visited: set[str] = set()
    stack: set[str] = set()
    path: list[str] = []
    cycles: list[tuple[str, ...]] = []

    def dfs(u: str) -> None:
        visited.add(u)
        stack.add(u)
        path.append(u)
        for v in sorted(edges.get(u, ())):
            if v not in visited:
                dfs(v)
            elif v in stack:
                idx = path.index(v)
                cyc = path[idx:]
                m = min(cyc)
                mi = cyc.index(m)
                norm = tuple(cyc[mi:] + cyc[:mi] + [m])
                if norm not in cycles:
                    cycles.append(norm)
        path.pop()
        stack.remove(u)

    for n in sorted(edges.keys()):
        if n not in visited:
            dfs(n)
    return cycles


# ---------------------------------------------------------------------------
# 1. Circular dependency checks
# ---------------------------------------------------------------------------

def parse_rust_use_targets(prod_text: str) -> tuple[set[str], set[str]]:
    """
    Extract referenced `crate::<mod>...` and `super::<mod>...` module paths,
    handling grouped imports like `use crate::{auth::service, oidc::{repo, service}};`.
    """
    crate_paths: set[str] = set()
    super_paths: set[str] = set()

    # Expand multi-line `use crate::{...};` and `use super::{...};`
    def expand_use_tree(prefix: str, body: str, out: set[str]) -> None:
        # Remove comments
        body = re.sub(r"//.*", "", body)
        # Split top-level commas outside braces
        parts: list[str] = []
        depth = 0
        cur: list[str] = []
        for ch in body:
            if ch == "{":
                depth += 1
                cur.append(ch)
            elif ch == "}":
                depth -= 1
                cur.append(ch)
            elif ch == "," and depth == 0:
                parts.append("".join(cur).strip())
                cur = []
            else:
                cur.append(ch)
        tail = "".join(cur).strip()
        if tail:
            parts.append(tail)

        for part in parts:
            if not part:
                continue
            if "{" in part and part.endswith("}"):
                head, rest = part.split("{", 1)
                head = head.strip().rstrip(":").strip()
                new_prefix = f"{prefix}::{head}" if head else prefix
                expand_use_tree(new_prefix, rest[:-1], out)
            else:
                item = re.split(r"\s+as\s+", part)[0].strip()
                if item == "self":
                    out.add(prefix)
                elif item:
                    out.add(f"{prefix}::{item}" if prefix else item)

    for m in re.finditer(r"\buse\s+(crate|super)::([^;]+);", prod_text, re.DOTALL):
        root_kw, body = m.group(1), m.group(2).strip()
        target_set = crate_paths if root_kw == "crate" else super_paths
        if body.startswith("{") and body.endswith("}"):
            expand_use_tree("", body[1:-1], target_set)
        else:
            expand_use_tree("", body, target_set)

    # Also catch inline path expressions `crate::foo::bar` and `super::foo::bar`
    for m in re.finditer(r"\bcrate::([a-zA-Z0-9_]+(?:::[a-zA-Z0-9_]+){0,2})", prod_text):
        crate_paths.add(m.group(1))
    for m in re.finditer(r"\bsuper::([a-zA-Z0-9_]+(?:::[a-zA-Z0-9_]+)?)", prod_text):
        super_paths.add(m.group(1))

    return crate_paths, super_paths


def rust_file_to_mod(rel_posix: str) -> str:
    if rel_posix in ("main.rs", "lib.rs"):
        return rel_posix[:-3]
    if rel_posix.endswith("/mod.rs"):
        return rel_posix[:-7].replace("/", "::")
    return rel_posix[:-3].replace("/", "::")


def check_rust_cycles(label: str, crate_src: Path) -> list[str]:
    if not crate_src.exists():
        return []
    known_mods: set[str] = set()
    files: list[tuple[Path, str, str]] = []
    for dp, _, fn in os.walk(crate_src):
        for f in fn:
            if f.endswith(".rs"):
                full = Path(dp) / f
                rel = full.relative_to(crate_src).as_posix()
                mod = rust_file_to_mod(rel)
                known_mods.add(mod)
                files.append((full, rel, mod))

    top_mods = {km.split("::")[0] for km in known_mods}
    top_edges: dict[str, set[str]] = collections.defaultdict(set)
    sub_edges: dict[str, set[str]] = collections.defaultdict(set)

    for full, _, mod in files:
        prod = strip_rust_tests(full.read_text(encoding="utf-8", errors="ignore"))
        crate_paths, super_paths = parse_rust_use_targets(prod)
        top_src = mod.split("::")[0]

        for cp in crate_paths:
            segs = [s for s in cp.split("::") if s]
            if not segs:
                continue
            if segs[0] != top_src and segs[0] in top_mods:
                top_edges[top_src].add(segs[0])
            # Most specific known module
            for depth in (3, 2, 1):
                if len(segs) >= depth:
                    cand = "::".join(segs[:depth])
                    if cand in known_mods and cand != mod:
                        sub_edges[mod].add(cand)
                        break

        if "::" in mod:
            parent = "::".join(mod.split("::")[:-1])
            for sp in super_paths:
                segs = [s for s in sp.split("::") if s]
                if not segs:
                    continue
                cand2 = f"{parent}::{segs[0]}"
                if cand2 in known_mods and cand2 != mod:
                    sub_edges[mod].add(cand2)

    violations: list[str] = []
    for cyc in find_cycles(top_edges):
        violations.append(f"[{label}] top-level cycle: {' -> '.join(cyc)}")
    for cyc in find_cycles(sub_edges):
        # Skip duplicates if already identical to top-level
        txt = f"[{label}] submodule cycle: {' -> '.join(cyc)}"
        if all("::" in n for n in cyc) or f"[{label}] top-level cycle: {' -> '.join(cyc)}" not in violations:
            violations.append(txt)
    return violations


IMP_RE = re.compile(
    r"""(?:import|export)\s+(?:type\s+)?(?:[\s\S]*?\s+from\s+)?['"]([^'"]+)['"]|import\(\s*['"]([^'"]+)['"]\s*\)"""
)


def resolve_web_import(src_file: Path, spec: str) -> str | None:
    web_src = ROOT / "apps" / "web" / "src"
    if spec.startswith("@/"):
        base = web_src / spec[2:]
    elif spec.startswith("."):
        base = (src_file.parent / spec).resolve()
    else:
        return None
    candidates = [
        base,
        Path(str(base) + ".ts"),
        Path(str(base) + ".js"),
        Path(str(base) + ".svelte"),
        Path(str(base) + ".svelte.ts"),
        base / "index.ts",
        base / "index.js",
    ]
    for c in candidates:
        if c.is_file():
            try:
                return c.relative_to(ROOT).as_posix()
            except ValueError:
                return None
    return None


def check_web_cycles() -> list[str]:
    violations: list[str] = []

    web_root = ROOT / "apps" / "web" / "src"
    if web_root.exists():
        edges: dict[str, set[str]] = collections.defaultdict(set)
        for dp, dn, fn in os.walk(web_root):
            dn[:] = [d for d in dn if d != "wasm"]
            for f in fn:
                if f.endswith((".ts", ".js", ".svelte")):
                    full = Path(dp) / f
                    rel = full.relative_to(ROOT).as_posix()
                    txt = full.read_text(encoding="utf-8", errors="ignore")
                    for m in IMP_RE.finditer(txt):
                        spec = m.group(1) or m.group(2)
                        if spec:
                            tgt = resolve_web_import(full, spec)
                            if tgt and tgt != rel:
                                edges[rel].add(tgt)
        for cyc in find_cycles(edges):
            violations.append(f"[apps/web] file cycle: {' -> '.join(cyc)}")

    return violations


DART_DIRECTIVE_RE = re.compile(
    r"""^\s*(?:import|export|part)\s+['"]([^'"]+)['"]""",
    re.MULTILINE,
)


def is_generated_dart(filename: str) -> bool:
    return filename.endswith((".g.dart", ".freezed.dart"))


def resolve_dart_import(src_file: Path, uri: str) -> str | None:
    mobile_lib = ROOT / "apps" / "mobile" / "lib"
    if uri.startswith("package:ridge_mobile/"):
        target = mobile_lib / uri[len("package:ridge_mobile/") :]
    elif uri.startswith(("dart:", "package:")):
        return None
    else:
        target = (src_file.parent / uri).resolve()

    if target.is_file():
        try:
            return target.relative_to(ROOT).as_posix()
        except ValueError:
            return None
    return None


def check_mobile_cycles() -> list[str]:
    violations: list[str] = []
    mobile_lib = ROOT / "apps" / "mobile" / "lib"
    if not mobile_lib.exists():
        return violations

    edges: dict[str, set[str]] = collections.defaultdict(set)
    for dp, _, fn in os.walk(mobile_lib):
        for f in fn:
            if not f.endswith(".dart") or is_generated_dart(f):
                continue
            full = Path(dp) / f
            rel = full.relative_to(ROOT).as_posix()
            txt = full.read_text(encoding="utf-8", errors="ignore")
            for m in DART_DIRECTIVE_RE.finditer(txt):
                tgt = resolve_dart_import(full, m.group(1))
                if tgt and tgt != rel:
                    edges[rel].add(tgt)

    for cyc in find_cycles(edges):
        violations.append(f"[apps/mobile] file cycle: {' -> '.join(cyc)}")
    return violations


def check_all_cycles() -> list[str]:
    out: list[str] = []
    for label, rel in [
        ("apps/server", "apps/server/src"),
        ("crates/ridge-core", "crates/ridge-core/src"),
        ("crates/ridge-cache", "crates/ridge-cache/src"),
        ("crates/ridge-stl", "crates/ridge-stl/src"),
    ]:
        out.extend(check_rust_cycles(label, ROOT / rel))
    out.extend(check_web_cycles())
    out.extend(check_mobile_cycles())
    return out


# ---------------------------------------------------------------------------
# 2. Direct SQL outside repositories (apps/server)
# ---------------------------------------------------------------------------

SQL_QUERY_RE = re.compile(r"\bsqlx::(query|query_as|query_scalar)\b")


def is_repo_file(rel_posix: str) -> bool:
    name = Path(rel_posix).name
    parts = rel_posix.split("/")
    return name == "repo.rs" or "repo" in parts[:-1]


def check_sql_outside_repos() -> list[str]:
    violations: list[str] = []
    for app_dir in ("apps/server/src",):
        base = ROOT / app_dir
        if not base.exists():
            continue
        for dp, _, fn in os.walk(base):
            for f in fn:
                if not f.endswith(".rs"):
                    continue
                full = Path(dp) / f
                rel = full.relative_to(ROOT).as_posix()
                if is_repo_file(rel):
                    continue
                prod = strip_rust_tests(full.read_text(encoding="utf-8", errors="ignore"))
                for lineno, line in enumerate(prod.splitlines(), 1):
                    if SQL_QUERY_RE.search(line):
                        violations.append(f"{rel}:{lineno}: direct SQL outside repo: {line.strip()[:90]}")
    return violations


# ---------------------------------------------------------------------------
# 3. Transport / Axum leakage into services, repos, dem, crypto
# ---------------------------------------------------------------------------

TRANSPORT_RE = re.compile(
    r"\b(axum::|StatusCode|IntoResponse|HeaderMap|HeaderValue|CookieJar|FromRequestParts)\b"
)
API_ERROR_IN_SERVICE_RE = re.compile(r"\b(ApiError)\b")


def check_transport_isolation() -> list[str]:
    violations: list[str] = []
    for app_dir in ("apps/server/src",):
        base = ROOT / app_dir
        if not base.exists():
            continue
        for dp, _, fn in os.walk(base):
            for f in fn:
                if not f.endswith(".rs"):
                    continue
                full = Path(dp) / f
                rel = full.relative_to(ROOT).as_posix()
                parts = rel.split("/")
                is_service = f == "service.rs" or "service" in parts[:-1]
                is_repo = is_repo_file(rel)
                is_dem = "dem" in parts[:-1]
                is_crypto = f == "crypto.rs"
                if not (is_service or is_repo or is_dem or is_crypto):
                    continue
                prod = strip_rust_tests(full.read_text(encoding="utf-8", errors="ignore"))
                for lineno, line in enumerate(prod.splitlines(), 1):
                    if TRANSPORT_RE.search(line):
                        violations.append(f"{rel}:{lineno}: transport/HTTP type in non-HTTP layer: {line.strip()[:90]}")
                    if (is_service or is_dem) and API_ERROR_IN_SERVICE_RE.search(line):
                        violations.append(f"{rel}:{lineno}: HTTP-coupled error ({API_ERROR_IN_SERVICE_RE.search(line).group(1)}) in service/dem: {line.strip()[:90]}")
    return violations


# ---------------------------------------------------------------------------
# 4. Cross-domain repo leakage (`pub mod repo` or importing sibling `repo`)
# ---------------------------------------------------------------------------

def check_cross_domain_repos() -> list[str]:
    violations: list[str] = []
    for app_dir in ("apps/server/src",):
        base = ROOT / app_dir
        if not base.exists():
            continue
        for dp, _, fn in os.walk(base):
            for f in fn:
                if not f.endswith(".rs"):
                    continue
                full = Path(dp) / f
                rel = full.relative_to(ROOT).as_posix()
                prod = strip_rust_tests(full.read_text(encoding="utf-8", errors="ignore"))
                rel_mod = rust_file_to_mod(full.relative_to(base).as_posix())
                own_domain = rel_mod.split("::")[0]
                for lineno, line in enumerate(prod.splitlines(), 1):
                    if re.search(r"\bpub\s+mod\s+repo\b", line):
                        violations.append(f"{rel}:{lineno}: `pub mod repo` exposes repository outside domain")
                crate_paths, _ = parse_rust_use_targets(prod)
                for cp in crate_paths:
                    segs = cp.split("::")
                    if len(segs) >= 2 and segs[1] == "repo" and segs[0] != own_domain:
                        violations.append(f"{rel}: cross-domain repo import `crate::{cp}` from domain `{own_domain}`")
    return violations


# ---------------------------------------------------------------------------
# 5. FromRow combined with Serialize/Deserialize & SQL error leak in error.rs
# ---------------------------------------------------------------------------

def check_entities_and_error_leaks() -> list[str]:
    violations: list[str] = []
    for app_dir in ("apps/server/src",):
        base = ROOT / app_dir
        if not base.exists():
            continue
        for dp, _, fn in os.walk(base):
            for f in fn:
                if not f.endswith(".rs"):
                    continue
                full = Path(dp) / f
                rel = full.relative_to(ROOT).as_posix()
                prod = strip_rust_tests(full.read_text(encoding="utf-8", errors="ignore"))
                # Check adjacent derive blocks for FromRow + Serialize/Deserialize
                for m in re.finditer(r"((?:#\[derive\([^\]]+\)\]\s*)+)pub\s+struct\s+([A-Za-z0-9_]+)", prod):
                    derives = m.group(1)
                    struct_name = m.group(2)
                    if "FromRow" in derives and ("Serialize" in derives or "Deserialize" in derives):
                        violations.append(f"{rel}: DB entity `{struct_name}` derives both FromRow and Serialize/Deserialize")

    # Check apps/server/src/error.rs for raw sqlx::Error leak
    server_err = ROOT / "apps/server/src/error.rs"
    if server_err.exists():
        txt = server_err.read_text(encoding="utf-8", errors="ignore")
        if "RidgeError::Db(other.to_string())" in txt and "self.0.to_string()" in txt:
            violations.append("apps/server/src/error.rs: raw sqlx::Error message leaked in HTTP 500 response body")
    return violations


# ---------------------------------------------------------------------------
# 6. Frontend transport/UI purity & dead files
# ---------------------------------------------------------------------------

ALLOWED_RAW_BUTTON_UI_FILES = {
    "apps/web/src/shared/ui/Button.svelte",
    "apps/web/src/shared/ui/Pressable.svelte",
    "apps/web/src/shared/ui/Chip.svelte",
    "apps/web/src/shared/ui/Switch.svelte",
    "apps/web/src/shared/ui/SegmentedControl.svelte",
    "apps/web/src/shared/ui/ColorSwatches.svelte",
    "apps/web/src/shared/ui/ActionMenu.svelte",
}
RAW_BUTTON_RE = re.compile(r"<button(?:\s|>|/)")


def strip_html_comments_preserve_lines(text: str) -> str:
    return re.sub(
        r"<!--[\s\S]*?-->",
        lambda m: re.sub(r"[^\n]", " ", m.group(0)),
        text,
    )


def check_web_rules() -> list[str]:
    violations: list[str] = []
    web_src = ROOT / "apps/web/src"
    if not web_src.exists():
        return violations

    for dp, dn, fn in os.walk(web_src):
        dn[:] = [d for d in dn if d != "wasm"]
        for f in fn:
            if not f.endswith((".ts", ".js", ".svelte")):
                continue
            full = Path(dp) / f
            rel = full.relative_to(ROOT).as_posix()
            txt = full.read_text(encoding="utf-8", errors="ignore")

            # Direct fetch() / apiFetch() in .svelte or *.svelte.ts stores
            if f.endswith(".svelte") or f.endswith(".svelte.ts"):
                for lineno, line in enumerate(txt.splitlines(), 1):
                    if re.search(r"\b(fetch|apiFetch)\s*\(", line):
                        violations.append(f"{rel}:{lineno}: direct HTTP call in UI/store: {line.strip()[:80]}")

            # alert() / confirm() / prompt() in stores
            if f.endswith(".svelte.ts"):
                for lineno, line in enumerate(txt.splitlines(), 1):
                    if re.search(r"\b(alert|confirm|prompt)\s*\(", line):
                        violations.append(f"{rel}:{lineno}: browser dialog inside store: {line.strip()[:80]}")

            # Pure UI layer check (shared/ui)
            if "/ui/" in rel and not rel.endswith(".css"):
                for m in IMP_RE.finditer(txt):
                    spec = m.group(1) or m.group(2)
                    if not spec:
                        continue
                    tgt = resolve_web_import(full, spec)
                    if tgt and "/ui/" not in tgt:
                        violations.append(f"{rel}: pure UI module imports non-UI `{tgt}`")

            # Raw <button> forbidden outside dedicated shared/ui interactive primitives
            if f.endswith(".svelte") and rel not in ALLOWED_RAW_BUTTON_UI_FILES:
                clean_txt = strip_html_comments_preserve_lines(txt)
                for lineno, line in enumerate(clean_txt.splitlines(), 1):
                    if RAW_BUTTON_RE.search(line):
                        violations.append(
                            f"{rel}:{lineno}: raw `<button>` outside shared/ui primitives (use Button, Pressable, Chip, or SegmentedControl)"
                        )

    return violations


MOBILE_PURE_UI_FORBIDDEN_PREFIXES = (
    "apps/mobile/lib/features/",
    "apps/mobile/lib/shared/api/",
    "apps/mobile/lib/shared/db/",
    "apps/mobile/lib/shared/geo/",
    "apps/mobile/lib/shared/platform/",
    "apps/mobile/lib/app/",
)

MOBILE_UI_FORBIDDEN_PACKAGES = (
    "package:dio/",
    "package:http/",
    "package:drift/",
)

MOBILE_UI_DIRECT_IO_RE = re.compile(
    r"\b(Dio|HttpClient|DriftDatabase|NativeDatabase)\s*\("
)


def check_mobile_rules() -> list[str]:
    violations: list[str] = []
    mobile_lib = ROOT / "apps" / "mobile" / "lib"
    if not mobile_lib.exists():
        return violations

    for dp, _, fn in os.walk(mobile_lib):
        for f in fn:
            if not f.endswith(".dart") or is_generated_dart(f):
                continue
            full = Path(dp) / f
            rel = full.relative_to(ROOT).as_posix()
            parts = rel.split("/")
            txt = full.read_text(encoding="utf-8", errors="ignore")

            is_shared_ui = rel.startswith("apps/mobile/lib/shared/ui/")
            is_screen_or_widget = "screens" in parts[:-1] or "widgets" in parts[:-1]

            for m in DART_DIRECTIVE_RE.finditer(txt):
                uri = m.group(1)
                tgt = resolve_dart_import(full, uri)

                if is_shared_ui:
                    if tgt and not tgt.startswith("apps/mobile/lib/shared/ui/"):
                        violations.append(
                            f"{rel}: pure shared/ui module imports non-UI `{tgt}`"
                        )
                    elif tgt and tgt.startswith(MOBILE_PURE_UI_FORBIDDEN_PREFIXES):
                        violations.append(
                            f"{rel}: pure shared/ui module imports forbidden layer `{tgt}`"
                        )
                    elif uri.startswith(MOBILE_UI_FORBIDDEN_PACKAGES):
                        violations.append(
                            f"{rel}: pure shared/ui module imports forbidden package `{uri}`"
                        )

                if is_screen_or_widget:
                    if uri.startswith(MOBILE_UI_FORBIDDEN_PACKAGES):
                        violations.append(
                            f"{rel}: direct network/DB package import `{uri}` inside screens/widgets"
                        )
                    if tgt and (
                        tgt.startswith("apps/mobile/lib/shared/db/")
                        or tgt == "apps/mobile/lib/shared/api/api_client.dart"
                    ):
                        violations.append(
                            f"{rel}: direct transport/DB module `{tgt}` imported inside screens/widgets"
                        )

            if is_screen_or_widget:
                for lineno, line in enumerate(txt.splitlines(), 1):
                    stripped = line.strip()
                    if stripped.startswith("//"):
                        continue
                    if MOBILE_UI_DIRECT_IO_RE.search(line):
                        violations.append(
                            f"{rel}:{lineno}: direct Dio/HttpClient/Drift usage inside screens/widgets: {stripped[:80]}"
                        )

    return violations


def check_dead_files() -> list[str]:
    candidates = [
        "apps/web/src/lib/Counter.svelte",
        "apps/web/src/assets/hero.png",
        "apps/web/src/assets/svelte.svg",
        "apps/web/src/assets/vite.svg",
        "crates/ridge-core/src/map/camera.rs",
    ]
    return [f"dead file still present: {p}" for p in candidates if (ROOT / p).exists()]


# ---------------------------------------------------------------------------
# 7. File size budgets (prod LOC)
# ---------------------------------------------------------------------------

def check_file_sizes() -> list[str]:
    violations: list[str] = []
    scan_specs = [
        ("apps/server/src", (".rs",), APP_MAX_PROD_LOC),
        ("apps/web/src", (".ts", ".js", ".svelte"), APP_MAX_PROD_LOC),
        ("apps/mobile/lib", (".dart",), APP_MAX_PROD_LOC),
        ("crates", (".rs",), CRATE_MAX_PROD_LOC),
    ]
    for rel_dir, exts, limit in scan_specs:
        base = ROOT / rel_dir
        if not base.exists():
            continue
        for dp, dn, fn in os.walk(base):
            dn[:] = [d for d in dn if d not in ("wasm", "target", "node_modules", ".dart_tool", "build")]
            for f in fn:
                if not f.endswith(exts):
                    continue
                if (
                    f == "tests.rs"
                    or f.endswith("_tests.rs")
                    or f.endswith((".test.ts", ".spec.ts"))
                    or is_generated_dart(f)
                ):
                    continue
                full = Path(dp) / f
                rel = full.relative_to(ROOT).as_posix()
                if "/tests/" in f"/{rel}":
                    continue
                txt = full.read_text(encoding="utf-8", errors="ignore")
                prod = strip_rust_tests(txt) if f.endswith(".rs") else txt
                loc = count_non_empty_or_total_lines(prod)
                if loc > limit:
                    violations.append(f"{rel}: {loc} prod LOC (limit {limit})")
    return sorted(violations)


# ---------------------------------------------------------------------------
# 8. Inline tests in production files (tests must live in separate files)
# ---------------------------------------------------------------------------

INLINE_TEST_RE = re.compile(r"#\[cfg\(test\)\]\s*mod\s+\w+\s*\{|#\[(?:tokio::)?test\]")


def check_inline_tests() -> list[str]:
    violations: list[str] = []
    for rel_dir in ("apps/server/src", "crates"):
        base = ROOT / rel_dir
        if not base.exists():
            continue
        for dp, dn, fn in os.walk(base):
            dn[:] = [d for d in dn if d not in ("target", "tests")]
            for f in fn:
                if not f.endswith(".rs"):
                    continue
                if f == "tests.rs" or f.endswith("_tests.rs"):
                    continue
                full = Path(dp) / f
                rel = full.relative_to(ROOT).as_posix()
                if "/tests/" in f"/{rel}":
                    continue
                txt = full.read_text(encoding="utf-8", errors="ignore")
                m = INLINE_TEST_RE.search(txt)
                if m:
                    lineno = txt[: m.start()].count("\n") + 1
                    violations.append(f"{rel}:{lineno}: inline test block in production file (move to separate test file)")
    return sorted(violations)


CHECKS = {
    "cycles": ("Circular dependencies", check_all_cycles),
    "sql": ("SQL outside repositories", check_sql_outside_repos),
    "transport": ("Transport/HTTP leakage in services/repos", check_transport_isolation),
    "cross_repo": ("Cross-domain repo exposure/imports", check_cross_domain_repos),
    "entities": ("DB entity serialization & SQL error leak", check_entities_and_error_leaks),
    "web": ("Frontend store/UI transport & purity rules", check_web_rules),
    "mobile": ("Mobile Flutter UI purity & transport isolation", check_mobile_rules),
    "dead_files": ("Known dead template/unused files", check_dead_files),
    "inline_tests": ("Inline tests inside production files", check_inline_tests),
    "file_sizes": ("Production file size budgets", check_file_sizes),
}


def main() -> int:
    parser = argparse.ArgumentParser(description="Verify Ridge architectural invariants.")
    parser.add_argument("--report", action="store_true", help="Print full report and exit 0")
    parser.add_argument("--strict", action="store_true", help="Exit 1 if any violation remains")
    parser.add_argument(
        "--check",
        type=str,
        default="",
        help=f"Comma-separated subset of checks to enforce: {','.join(CHECKS.keys())}",
    )
    args = parser.parse_args()

    selected = list(CHECKS.keys())
    if args.check:
        selected = [c.strip() for c in args.check.split(",") if c.strip()]
        unknown = [c for c in selected if c not in CHECKS]
        if unknown:
            print(f"Unknown check(s): {', '.join(unknown)}", file=sys.stderr)
            return 2

    total = 0
    print("=== Ridge Architecture Verification ===")
    for key in selected:
        label, fn = CHECKS[key]
        hits = fn()
        total += len(hits)
        status = "PASS" if not hits else f"FAIL ({len(hits)})"
        print(f"\n[{status}] {key}: {label}")
        for h in hits:
            print(f"  - {h}")

    print(f"\n=== Summary: {total} violation(s) across {len(selected)} check(s) ===")
    if args.strict or (args.check and not args.report):
        return 0 if total == 0 else 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
