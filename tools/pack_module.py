#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Deterministic allowlisted KernelSU module ZIP packager for ace5pro_lz4kds.

Zero third-party dependencies (pure Python stdlib).

Security & compliance invariants enforced:
  - Only allowlisted pure-text module files + LICENSE + the CI-built
    oplus_bsp_hybridswap_zram.ko are packed.
  - Proprietary vendor binaries (e.g. oplus_bsp_zsmalloc.ko) are strictly forbidden.
  - All text entries are normalized to LF line endings with deterministic timestamps
    and POSIX permissions matching KernelSU preinit runner.c requirements.
  - Preinit directory footprint is verified well under ksud's 4 MiB LIMIT_TOTAL.
"""

import argparse
import hashlib
import os
import re
import shlex
import sys
import zipfile
from pathlib import Path

EXPECTED_MODID = "ace5pro_lz4kds"
STOCK_ZSMALLOC_PATH = "/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko"
PREINIT_LIMIT_TOTAL = 4 * 1024 * 1024
PREINIT_BLOCK = 4096
CONF_MAX_BYTES = 64 * 1024
CONF_LINE_MAX = 4096

# (source relative to repo root, archive path inside ZIP, POSIX mode, is_text)
TEXT_ALLOWLIST: tuple[tuple[str, str, int, bool], ...] = (
    ("LICENSE", "LICENSE", 0o644, True),
    ("module/customize.sh", "customize.sh", 0o755, True),
    ("module/module.prop", "module.prop", 0o644, True),
    ("module/preinit/preinit.conf", "preinit/preinit.conf", 0o644, True),
    ("module/service.sh", "service.sh", 0o755, True),
    ("module/uninstall.sh", "uninstall.sh", 0o755, True),
    ("module/zramctl.sh", "zramctl.sh", 0o755, True),
)

KO_C17_ARCHIVE_PATH = "lib/oplus_bsp_hybridswap_zram_c17.ko"
KO_C16_ARCHIVE_PATH = "lib/oplus_bsp_hybridswap_zram_c16.ko"
KO_ARCHIVE_PATHS = frozenset({KO_C17_ARCHIVE_PATH, KO_C16_ARCHIVE_PATH})
KO_MODE = 0o644
FIXED_ZIP_TIME = (2026, 1, 1, 0, 0, 0)


class PackError(Exception):
    pass


def fail(msg: str) -> None:
    raise PackError(msg)


def parse_module_prop(raw: str) -> dict[str, str]:
    props: dict[str, str] = {}
    for line in raw.splitlines():
        s = line.strip()
        if not s or s.startswith("#"):
            continue
        if "=" not in s:
            fail(f"invalid module.prop line: {line!r}")
        k, v = s.split("=", 1)
        props[k.strip()] = v.strip()
    if props.get("id") != EXPECTED_MODID:
        fail(f"module.prop id={props.get('id')!r}, expected {EXPECTED_MODID!r}")
    if not props.get("version"):
        fail("module.prop missing version")
    if not re.fullmatch(r"[0-9]+", props.get("versionCode", "")):
        fail(f"module.prop invalid versionCode={props.get('versionCode')!r}")
    return props


def validate_preinit_conf(raw: str) -> None:
    encoded = raw.encode("utf-8")
    if len(encoded) > CONF_MAX_BYTES:
        fail(f"preinit.conf exceeds 64 KiB runner limit ({len(encoded)} bytes)")
    actions: list[list[str]] = []
    for lineno, line in enumerate(raw.splitlines(), 1):
        if len(line.encode("utf-8")) > CONF_LINE_MAX:
            fail(f"preinit.conf:{lineno} exceeds {CONF_LINE_MAX} bytes")
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        if "$" in stripped:
            fail(f"preinit.conf:{lineno} contains '$'; runner.c does not expand variables")
        tokens = shlex.split(stripped)
        if not tokens:
            continue
        act = tokens[0].rstrip("?")
        if act not in ("insmod", "exec", "write"):
            fail(f"preinit.conf:{lineno} unknown runner.c action: {tokens[0]!r}")
        actions.append(tokens)

    if len(actions) < 2:
        fail(f"preinit.conf must have at least 2 insmod actions, got {len(actions)}")
    if actions[0][0] != "insmod" or len(actions[0]) < 2 or actions[0][1] != STOCK_ZSMALLOC_PATH:
        fail(
            f"preinit.conf first action must load stock zsmalloc at {STOCK_ZSMALLOC_PATH!r}, "
            f"got {actions[0]!r}"
        )
    if actions[1][0] != "insmod" or len(actions[1]) < 2 or actions[1][1] != "oplus_bsp_hybridswap_zram.ko":
        fail(
            "preinit.conf second action must load 'oplus_bsp_hybridswap_zram.ko', "
            f"got {actions[1]!r}"
        )


def check_repo_module_tree_clean(module_dir: Path) -> None:
    if not module_dir.is_dir():
        fail(f"missing module directory: {module_dir}")
    for p in module_dir.rglob("*"):
        if not p.is_file():
            continue
        if p.suffix.lower() in (".ko", ".zip", ".o", ".pyc", ".tgz"):
            fail(f"forbidden binary/artifact inside module/: {p}")


def check_ko_header(ko_path: Path) -> bytes:
    if not ko_path.is_file():
        fail(f"KO file not found: {ko_path}")
    data = ko_path.read_bytes()
    if len(data) < 64 or data[:4] != b"\x7fELF" or data[4] != 2 or data[5] != 1:
        fail(f"{ko_path} is not a valid ELF64 little-endian object")
    if data[18] != 183 or data[19] != 0:
        fail(f"{ko_path} is not AArch64 (EM_AARCH64=183)")
    return data


def round_up_block(size: int) -> int:
    return ((size + PREINIT_BLOCK - 1) // PREINIT_BLOCK) * PREINIT_BLOCK


def write_zip_entry(zf: zipfile.ZipFile, arcname: str, payload: bytes, mode: int) -> None:
    zi = zipfile.ZipInfo(filename=arcname, date_time=FIXED_ZIP_TIME)
    zi.compress_type = zipfile.ZIP_DEFLATED
    zi.create_system = 3  # Unix
    zi.external_attr = ((0o100000 | mode) & 0xFFFF) << 16
    zf.writestr(zi, payload, compress_type=zipfile.ZIP_DEFLATED, compresslevel=9)


def verify_packed_zip(zip_path: Path, expected_names: set[str]) -> tuple[int, int]:
    preinit_base_blocks = PREINIT_BLOCK  # module preinit dir itself
    max_ko_blocks = 0
    with zipfile.ZipFile(zip_path, "r") as zf:
        bad = zf.testzip()
        if bad is not None:
            fail(f"corrupt ZIP member: {bad}")
        names = set(zf.namelist())
        if names != expected_names:
            extra = sorted(names - expected_names)
            missing = sorted(expected_names - names)
            fail(f"ZIP allowlist mismatch: extra={extra}, missing={missing}")
        for name in sorted(names):
            if "zsmalloc" in name.lower():
                fail(f"forbidden proprietary zsmalloc file in ZIP: {name}")
            raw = zf.read(name)
            if name not in KO_ARCHIVE_PATHS and b"\r\n" in raw:
                fail(f"CRLF line endings detected in ZIP text entry: {name}")
            if name.startswith("preinit/"):
                if name.endswith(".ko"):
                    fail(f"preinit/ must not ship raw .ko directly in dual-variant ZIP: {name}")
                preinit_base_blocks += round_up_block(len(raw))
            if name in KO_ARCHIVE_PATHS:
                max_ko_blocks = max(max_ko_blocks, round_up_block(len(raw)))
    # Effective preinit/ footprint after customize.sh copies the single selected KO variant
    preinit_blocks = preinit_base_blocks + max_ko_blocks
    if preinit_blocks > PREINIT_LIMIT_TOTAL:
        fail(
            f"preinit/ footprint {preinit_blocks} bytes exceeds ksud LIMIT_TOTAL "
            f"({PREINIT_LIMIT_TOTAL} bytes)"
        )
    return len(expected_names), preinit_blocks


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description="Allowlisted KernelSU module ZIP packager (dual-variant C17+C16)")
    ap.add_argument("--repo-root", default=".", help="Repository root containing module/ and LICENSE")
    ap.add_argument("--ko-c17", required=True, help="Path to verified C17 oplus_bsp_hybridswap_zram_c17.ko")
    ap.add_argument("--ko-c16", required=True, help="Path to verified C16/C15 oplus_bsp_hybridswap_zram_c16.ko")
    ap.add_argument("--out-dir", required=True, help="Output directory for ZIP and .sha256")
    ap.add_argument("--zip-name", default="", help="Optional explicit output ZIP filename")
    args = ap.parse_args(argv)

    repo_root = Path(args.repo_root).resolve()
    ko_c17_path = Path(args.ko_c17).resolve()
    ko_c16_path = Path(args.ko_c16).resolve()
    out_dir = Path(args.out_dir).resolve()

    check_repo_module_tree_clean(repo_root / "module")
    ko_c17_bytes = check_ko_header(ko_c17_path)
    ko_c16_bytes = check_ko_header(ko_c16_path)

    entries: list[tuple[str, bytes, int]] = []
    props: dict[str, str] = {}
    for rel_src, arcname, mode, is_text in TEXT_ALLOWLIST:
        src = repo_root / rel_src
        if not src.is_file():
            fail(f"missing allowlisted source file: {src}")
        raw_bytes = src.read_bytes()
        if is_text:
            if b"\x00" in raw_bytes:
                fail(f"NUL byte found in text file: {src}")
            text = raw_bytes.decode("utf-8").replace("\r\n", "\n").replace("\r", "\n")
            if arcname == "module.prop":
                props = parse_module_prop(text)
            elif arcname == "preinit/preinit.conf":
                validate_preinit_conf(text)
            payload = text.encode("utf-8")
        else:
            payload = raw_bytes
        entries.append((arcname, payload, mode))

    entries.append((KO_C17_ARCHIVE_PATH, ko_c17_bytes, KO_MODE))
    entries.append((KO_C16_ARCHIVE_PATH, ko_c16_bytes, KO_MODE))
    entries.sort(key=lambda item: item[0])

    zip_name = args.zip_name or f"ace5pro-lz4kds-{props['version']}-pkr110.zip"
    out_dir.mkdir(parents=True, exist_ok=True)
    zip_path = out_dir / zip_name

    with zipfile.ZipFile(zip_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for arcname, payload, mode in entries:
            write_zip_entry(zf, arcname, payload, mode)

    expected_names = {arcname for arcname, _, _ in entries}
    count, preinit_bytes = verify_packed_zip(zip_path, expected_names)

    digest = hashlib.sha256(zip_path.read_bytes()).hexdigest()
    sha_path = out_dir / f"{zip_name}.sha256"
    sha_path.write_text(f"{digest}  {zip_name}\n", encoding="utf-8", newline="\n")

    print(
        f"PACK OK: {zip_path.name} ({zip_path.stat().st_size} bytes, {count} entries, "
        f"preinit_usage={preinit_bytes}/{PREINIT_LIMIT_TOTAL} bytes)"
    )
    print(f"SHA256:  {digest}  {zip_name}")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except PackError as exc:
        sys.stderr.write(f"PACK FAILED: {exc}\n")
        sys.exit(1)
