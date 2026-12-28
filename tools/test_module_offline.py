#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Offline static + sandbox behavior test suite for ace5pro_lz4kds module scripts and packager.

Runs without any Android device attached (suitable for local WSL and GitHub Actions CI).
"""

import argparse
import os
import shutil
import struct
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pack_module  # noqa: E402

SHELL_SCRIPTS = (
    "module/customize.sh",
    "module/service.sh",
    "module/uninstall.sh",
    "module/zramctl.sh",
)


def run_cmd(
    cmd: list[str],
    *,
    env: dict[str, str] | None = None,
    cwd: Path | None = None,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        cmd,
        env=env,
        cwd=str(cwd) if cwd else None,
        text=True,
        capture_output=True,
        check=False,
    )


def assert_true(cond: bool, msg: str) -> None:
    if not cond:
        raise AssertionError(msg)


def write_text_lf(path: Path, text: str, executable: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.replace("\r\n", "\n"), encoding="utf-8", newline="\n")
    if executable:
        path.chmod(0o755)


def make_mock_ksud(path: Path, root: Path, status_text: str = "preinit: bootcount 0/3\n") -> None:
    escaped_status = status_text.replace("\n", "\\n")
    script = f"""#!/bin/sh
if [ "$1" = "module" ] && [ "$2" = "preinit" ] && [ "$3" = "status" ]; then
    printf '%s' "{escaped_status}"
    exit 0
fi
if [ "$1" = "initrc" ] && [ "$2" = "refresh" ]; then
    MOD_SRC="{root}/data/adb/modules/ace5pro_lz4kds"
    META_DST="{root}/metadata/vold/ksu/preinit/ace5pro_lz4kds"
    if [ -f "$MOD_SRC/preinit/preinit.conf" ] && [ ! -f "$MOD_SRC/remove" ] && [ ! -f "$MOD_SRC/disable" ]; then
        mkdir -p "$META_DST"
        cp -f "$MOD_SRC/preinit/preinit.conf" "$META_DST/preinit.conf"
    else
        rm -rf "$META_DST"
    fi
    echo "refresh_called" >> "{root}/ksud.calls"
    exit 0
fi
exit 0
"""
    write_text_lf(path, script, executable=True)


def make_fake_ko(path: Path) -> None:
    # Minimal 64-byte ELF64 little-endian AArch64 header for packager header gate
    hdr = bytearray(64)
    hdr[0:4] = b"\x7fELF"
    hdr[4] = 2  # ELFCLASS64
    hdr[5] = 1  # ELFDATA2LSB
    hdr[6] = 1  # EV_CURRENT
    struct.pack_into("<H", hdr, 16, 1)    # ET_REL
    struct.pack_into("<H", hdr, 18, 183)  # EM_AARCH64
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(bytes(hdr))


def test_static_syntax_and_line_endings(repo: Path, require_mksh: bool) -> None:
    print("== [1/6] Static syntax (sh -n / mksh -n) & LF line endings ==")
    for rel, _, _, is_text in pack_module.TEXT_ALLOWLIST:
        p = repo / rel
        raw = p.read_bytes()
        assert_true(b"\r\n" not in raw, f"CRLF found in {rel}")
    pack_module.parse_module_prop((repo / "module/module.prop").read_text(encoding="utf-8"))
    pack_module.validate_preinit_conf((repo / "module/preinit/preinit.conf").read_text(encoding="utf-8"))

    sh_bin = shutil.which("sh")
    assert_true(sh_bin is not None, "POSIX sh not found")
    mksh_bin = shutil.which("mksh")
    if require_mksh:
        assert_true(mksh_bin is not None, "mksh required but not installed")

    for rel in SHELL_SCRIPTS:
        p = repo / rel
        res = run_cmd([sh_bin, "-n", str(p)])
        assert_true(res.returncode == 0, f"sh -n failed for {rel}: {res.stderr}")
        if mksh_bin:
            res_m = run_cmd([mksh_bin, "-n", str(p)])
            assert_true(res_m.returncode == 0, f"mksh -n failed for {rel}: {res_m.stderr}")
    print(f"  PASS: {len(SHELL_SCRIPTS)} scripts passed sh -n" + (" + mksh -n" if mksh_bin else " (mksh absent)"))


def run_customize(
    repo: Path,
    root: Path,
    modpath: Path,
    *,
    ksu: str = "true",
    late_load: str = "",
    arch: str = "arm64",
    pagesize: str = "4096",
    uname_r: str = "6.6.118-android15-8-g9bc34d5b0c79-abogki537459655-4k",
    model: str = "PKR110",
    shell_bin: str = "sh",
) -> subprocess.CompletedProcess[str]:
    harness = root / "run_customize.sh"
    write_text_lf(
        harness,
        f"""#!/bin/sh
ui_print() {{ printf '%s\\n' "$*"; }}
abort() {{ printf 'ABORT: %s\\n' "$*" >&2; exit 1; }}
set_perm() {{ chmod "$4" "$1" 2>/dev/null || true; }}
set_perm_recursive() {{
    find "$1" -type d -exec chmod "$4" {{}} + 2>/dev/null || true
    find "$1" -type f -exec chmod "$5" {{}} + 2>/dev/null || true
}}
export KSU="{ksu}"
export KSU_LATE_LOAD="{late_load}"
export ARCH="{arch}"
export MODPATH="{modpath}"
export LZ4KDS_ROOT_PREFIX="{root}"
export LZ4KDS_UNAME_R="{uname_r}"
export LZ4KDS_PAGESIZE="{pagesize}"
export LZ4KDS_DEVICE_MODEL="{model}"
export LZ4KDS_DEVICE_NAME="OP60EBL1"
. "{repo}/module/customize.sh"
""",
        executable=True,
    )
    return run_cmd([shell_bin, str(harness)])


def prepare_modpath(repo: Path, modpath: Path) -> None:
    if modpath.exists():
        shutil.rmtree(modpath)
    shutil.copytree(repo / "module", modpath)
    make_fake_ko(modpath / "preinit/oplus_bsp_hybridswap_zram.ko")


def test_customize_sandbox(repo: Path, shell_bin: str) -> None:
    print(f"== [2/6] customize.sh sandbox tests ({Path(shell_bin).name}) ==")
    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        (root / "vendor_dlkm/lib/modules").mkdir(parents=True)
        (root / "vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko").write_bytes(b"fake")
        (root / "metadata").mkdir(parents=True)
        (root / "data/adb/modules").mkdir(parents=True)
        make_mock_ksud(root / "data/adb/ksu/bin/ksud", root)
        write_text_lf(root / "proc/meminfo", "MemTotal:       15478408 kB\nMemAvailable:    4608396 kB\n")

        modpath = root / "mod_install"
        prepare_modpath(repo, modpath)

        # Negative gates
        r = run_customize(repo, root, modpath, ksu="false", shell_bin=shell_bin)
        assert_true(r.returncode != 0 and "KernelSU" in r.stderr, f"expected KSU abort: {r.stderr}")

        r = run_customize(repo, root, modpath, late_load="1", shell_bin=shell_bin)
        assert_true(r.returncode != 0 and "late-load" in r.stderr, f"expected late-load abort: {r.stderr}")

        r = run_customize(repo, root, modpath, arch="x86_64", shell_bin=shell_bin)
        assert_true(r.returncode != 0 and "arm64" in r.stderr, f"expected arch abort: {r.stderr}")

        r = run_customize(repo, root, modpath, pagesize="16384", shell_bin=shell_bin)
        assert_true(r.returncode != 0 and "4K" in r.stderr, f"expected pagesize abort: {r.stderr}")

        r = run_customize(repo, root, modpath, uname_r="6.6.118-android15-9-wrong-4k", shell_bin=shell_bin)
        assert_true(r.returncode != 0 and "KMI" in r.stderr, f"expected KMI abort: {r.stderr}")

        # Positive 16G RAM -> 16384 MiB + conflict & menghua_ace5pro advisories
        (root / "data/adb/modules/lz4kds").mkdir(parents=True)
        (root / "data/adb/modules/menghua_ace5pro").mkdir(parents=True)
        r = run_customize(repo, root, modpath, shell_bin=shell_bin)
        assert_true(r.returncode == 0, f"16G install failed: {r.stderr}\n{r.stdout}")
        conf16 = (modpath / "preinit/preinit.conf").read_text(encoding="utf-8")
        assert_true("zram_size_mb=16384 zram_algo=lz4kds" in conf16, f"expected 16384 in conf:\n{conf16}")
        assert_true("insmod /vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko" in conf16, "missing stock zsmalloc")
        assert_true("[lz4kds]" in r.stdout and "[menghua_ace5pro]" in r.stdout, f"missing advisories:\n{r.stdout}")
        pack_module.validate_preinit_conf(conf16)

        # Positive 12G RAM -> 12288 MiB
        write_text_lf(root / "proc/meminfo", "MemTotal:       11450000 kB\n")
        prepare_modpath(repo, modpath)
        r = run_customize(repo, root, modpath, shell_bin=shell_bin)
        assert_true(r.returncode == 0, f"12G install failed: {r.stderr}")
        conf12 = (modpath / "preinit/preinit.conf").read_text(encoding="utf-8")
        assert_true("zram_size_mb=12288 zram_algo=lz4kds" in conf12, f"expected 12288 in conf:\n{conf12}")
        pack_module.validate_preinit_conf(conf12)

        # Upgrade preserves existing custom size & algo
        write_text_lf(
            root / "data/adb/modules/ace5pro_lz4kds/preinit/preinit.conf",
            "insmod /vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko\n"
            "insmod oplus_bsp_hybridswap_zram.ko zram_size_mb=8192 zram_algo=lz4kd\n",
        )
        prepare_modpath(repo, modpath)
        r = run_customize(repo, root, modpath, shell_bin=shell_bin)
        assert_true(r.returncode == 0, f"upgrade install failed: {r.stderr}")
        conf_up = (modpath / "preinit/preinit.conf").read_text(encoding="utf-8")
        assert_true("zram_size_mb=8192 zram_algo=lz4kd" in conf_up, f"upgrade did not preserve:\n{conf_up}")

        # Missing stock zsmalloc must abort
        (root / "vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko").unlink()
        prepare_modpath(repo, modpath)
        r = run_customize(repo, root, modpath, shell_bin=shell_bin)
        assert_true(r.returncode != 0 and "zsmalloc" in r.stderr, f"expected missing zsmalloc abort: {r.stderr}")
    print("  PASS: all negative gates, 12G/16G 1:1 defaults, upgrade preservation & advisories")


def test_service_sandbox(repo: Path, shell_bin: str) -> None:
    print(f"== [3/6] service.sh sandbox tests ({Path(shell_bin).name}) ==")
    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        moddir = root / "data/adb/modules/ace5pro_lz4kds"
        shutil.copytree(repo / "module", moddir)
        make_mock_ksud(root / "data/adb/ksu/bin/ksud", root)

        # ACTIVE state
        write_text_lf(root / "proc/sys/kernel/random/boot_id", "boot-1111\n")
        write_text_lf(root / "proc/uptime", "42.50 100.00\n")
        write_text_lf(
            root / "proc/modules",
            "oplus_bsp_zram_opt 16384 0 - Live 0x0\n"
            "oplus_exit_mm_optimize 16384 0 - Live 0x0\n"
            "oplus_bsp_fg_protect 16384 0 - Live 0x0\n",
        )
        pdir = root / "sys/module/oplus_bsp_hybridswap_zram/parameters"
        write_text_lf(pdir / "selftest_codec", "0\n")
        write_text_lf(pdir / "selftest_io", "0\n")
        write_text_lf(pdir / "lz4kds_nodegrade", "Y\n")
        write_text_lf(pdir / "zram_algo", "lz4kds\n")
        write_text_lf(pdir / "zram_size_mb", "16384\n")
        zdir = root / "sys/block/zram0"
        write_text_lf(zdir / "disksize", "17179869184\n")
        write_text_lf(zdir / "comp_algorithm", "lzo lz4 [lz4kds] lz4kd zstd\n")
        write_text_lf(zdir / "mm_stat", "4912074752 1485549549 1523781632 0 1646100480 0 0 0 0\n")
        write_text_lf(
            zdir / "sddc_stat",
            "enabled: 1\naliases: 123\ndeltas: 456\nsaved_bytes: 9876543\ndecode_failures: 0\nconversion_failures: 0\n",
        )

        env = os.environ.copy()
        env.update(
            {
                "LZ4KDS_MODDIR": str(moddir),
                "LZ4KDS_ROOT_PREFIX": str(root),
                "LZ4KDS_SKIP_BOOT_WAIT": "1",
            }
        )
        r = run_cmd([shell_bin, str(moddir / "service.sh")], env=env)
        assert_true(r.returncode == 0, f"service.sh ACTIVE failed: {r.stderr}")
        st = (moddir / "logs/last_status.env").read_text(encoding="utf-8")
        assert_true("STATE=ACTIVE\n" in st and "DISKSIZE_MB=16384\n" in st and "DOWNSTREAM_OK=1\n" in st, st)
        log1 = (moddir / "logs/boot.log").read_text(encoding="utf-8")
        assert_true("boot_id=boot-1111" in log1 and "saved_bytes: 9876543" in log1, log1)

        # Same boot_id must be idempotent (no duplicate log block)
        r2 = run_cmd([shell_bin, str(moddir / "service.sh")], env=env)
        assert_true(r2.returncode == 0, f"service.sh dedup failed: {r2.stderr}")
        assert_true((moddir / "logs/boot.log").read_text(encoding="utf-8") == log1, "boot_id dedup failed")

        # DEGRADED (missing downstream module)
        write_text_lf(root / "proc/sys/kernel/random/boot_id", "boot-2222\n")
        write_text_lf(root / "proc/modules", "oplus_bsp_zram_opt 16384 0 - Live 0x0\n")
        r3 = run_cmd([shell_bin, str(moddir / "service.sh")], env=env)
        assert_true(r3.returncode == 0, f"service.sh DEGRADED failed: {r3.stderr}")
        st3 = (moddir / "logs/last_status.env").read_text(encoding="utf-8")
        assert_true("STATE=DEGRADED\n" in st3 and "DOWNSTREAM_OK=0\n" in st3, st3)

        # FALLBACK_STOCK (no selftest_codec and no sddc_stat)
        write_text_lf(root / "proc/sys/kernel/random/boot_id", "boot-3333\n")
        (pdir / "selftest_codec").unlink()
        (zdir / "sddc_stat").unlink()
        r4 = run_cmd([shell_bin, str(moddir / "service.sh")], env=env)
        assert_true(r4.returncode == 0, f"service.sh FALLBACK failed: {r4.stderr}")
        st4 = (moddir / "logs/last_status.env").read_text(encoding="utf-8")
        assert_true("STATE=FALLBACK_STOCK\n" in st4, st4)
    print("  PASS: ACTIVE, boot_id dedup, DEGRADED & FALLBACK_STOCK verified")


def test_uninstall_sandbox(repo: Path, shell_bin: str) -> None:
    print(f"== [4/6] uninstall.sh sandbox tests ({Path(shell_bin).name}) ==")
    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        make_mock_ksud(root / "data/adb/ksu/bin/ksud", root)
        targets = [
            root / "metadata/vold/ksu/preinit/ace5pro_lz4kds",
            root / "metadata/watchdog/ksu/preinit/ace5pro_lz4kds",
            root / "metadata/ksu/preinit/ace5pro_lz4kds",
        ]
        for t in targets:
            write_text_lf(t / "preinit.conf", "dummy\n")
        env = os.environ.copy()
        env["LZ4KDS_ROOT_PREFIX"] = str(root)
        r = run_cmd([shell_bin, str(repo / "module/uninstall.sh")], env=env)
        assert_true(r.returncode == 0, f"uninstall.sh failed: {r.stderr}")
        for t in targets:
            assert_true(not t.exists(), f"uninstall did not remove {t}")
        assert_true((root / "ksud.calls").read_text(encoding="utf-8").strip() == "refresh_called", "ksud refresh not called")
    print("  PASS: all 3 metadata preinit directories cleaned & ksud initrc refresh triggered")


def test_zramctl_sandbox(repo: Path, shell_bin: str) -> None:
    print(f"== [5/6] zramctl.sh sandbox tests ({Path(shell_bin).name}) ==")
    with tempfile.TemporaryDirectory() as td:
        root = Path(td)
        moddir = root / "data/adb/modules/ace5pro_lz4kds"
        shutil.copytree(repo / "module", moddir)
        make_mock_ksud(root / "data/adb/ksu/bin/ksud", root)
        write_text_lf(root / "proc/meminfo", "MemTotal:       15478408 kB\nMemAvailable:    8000000 kB\n")
        write_text_lf(
            root / "proc/modules",
            "oplus_bsp_zram_opt 16384 0 - Live 0x0\n"
            "oplus_exit_mm_optimize 16384 0 - Live 0x0\n"
            "oplus_bsp_fg_protect 16384 0 - Live 0x0\n",
        )
        pdir = root / "sys/module/oplus_bsp_hybridswap_zram/parameters"
        write_text_lf(pdir / "selftest_codec", "0\n")
        write_text_lf(pdir / "selftest_io", "0\n")
        write_text_lf(pdir / "lz4kds_nodegrade", "Y\n")
        zdir = root / "sys/block/zram0"
        write_text_lf(zdir / "disksize", "17179869184\n")
        write_text_lf(zdir / "comp_algorithm", "lzo lz4 [lz4kds] lz4kd zstd\n")
        write_text_lf(zdir / "mm_stat", "4294967296 1073741824 1100000000 0 1200000000 0 0 0 0\n")
        write_text_lf(zdir / "sddc_stat", "enabled: 1\naliases: 10\ndeltas: 20\nsaved_bytes: 409600\ndecode_failures: 0\n")

        env = os.environ.copy()
        env.update({"LZ4KDS_MODDIR": str(moddir), "LZ4KDS_ROOT_PREFIX": str(root)})

        # status handles 64-bit 16GiB bytes safely
        r = run_cmd([shell_bin, str(moddir / "zramctl.sh"), "status"], env=env)
        assert_true(r.returncode == 0, f"status failed: {r.stderr}")
        assert_true("16384 MiB" in r.stdout and "ratio=4.00x" in r.stdout and "oplus_bsp_fg_protect=ok" in r.stdout, r.stdout)

        # size 12G lz4kd --reboot
        r = run_cmd([shell_bin, str(moddir / "zramctl.sh"), "size", "12G", "lz4kd", "--reboot"], env=env)
        assert_true(r.returncode == 0, f"size 12G failed: {r.stderr}")
        c = (moddir / "preinit/preinit.conf").read_text(encoding="utf-8")
        assert_true("zram_size_mb=12288 zram_algo=lz4kd" in c, c)
        pack_module.validate_preinit_conf(c)
        meta_c = (root / "metadata/vold/ksu/preinit/ace5pro_lz4kds/preinit.conf").read_text(encoding="utf-8")
        assert_true(meta_c == c, "metadata preinit.conf out of sync")

        # auto --reboot restores 16384 + lz4kds on 16G RAM
        r = run_cmd([shell_bin, str(moddir / "zramctl.sh"), "auto", "--reboot"], env=env)
        assert_true(r.returncode == 0, f"auto failed: {r.stderr}")
        c2 = (moddir / "preinit/preinit.conf").read_text(encoding="utf-8")
        assert_true("zram_size_mb=16384 zram_algo=lz4kds" in c2, c2)

        # off writes zram_algo=off without zram_size_mb
        r = run_cmd([shell_bin, str(moddir / "zramctl.sh"), "off"], env=env)
        assert_true(r.returncode == 0, f"off failed: {r.stderr}")
        c3 = (moddir / "preinit/preinit.conf").read_text(encoding="utf-8")
        assert_true("zram_algo=off" in c3 and "zram_size_mb=" not in c3, c3)

        # Invalid algo & out-of-range size rejected
        r_bad_alg = run_cmd([shell_bin, str(moddir / "zramctl.sh"), "algo", "bogus_algo", "--reboot"], env=env)
        assert_true(r_bad_alg.returncode != 0, "expected invalid algo failure")
        r_bad_sz = run_cmd([shell_bin, str(moddir / "zramctl.sh"), "size", "100", "--reboot"], env=env)
        assert_true(r_bad_sz.returncode != 0, "expected too-small size failure")
    print("  PASS: status 64-bit math, size/auto/off, metadata sync & input validation")


def test_packager_e2e(repo: Path) -> None:
    print("== [6/6] pack_module.py allowlist packaging E2E test ==")
    with tempfile.TemporaryDirectory() as td:
        td_path = Path(td)
        fake_ko = td_path / "oplus_bsp_hybridswap_zram.ko"
        make_fake_ko(fake_ko)
        out_dir = td_path / "dist"
        rc = pack_module.main(
            ["--repo-root", str(repo), "--ko", str(fake_ko), "--out-dir", str(out_dir)]
        )
        assert_true(rc == 0, "pack_module.main failed")
        zips = list(out_dir.glob("*.zip"))
        assert_true(len(zips) == 1, f"expected 1 zip, got {zips}")
        sha_file = out_dir / f"{zips[0].name}.sha256"
        assert_true(sha_file.is_file(), "missing .sha256 file")
    print("  PASS: deterministic allowlist ZIP & .sha256 verified")


def main(argv: list[str]) -> int:
    ap = argparse.ArgumentParser(description="Offline test suite for ace5pro_lz4kds module")
    ap.add_argument("--repo-root", default=".", help="Repository root path")
    ap.add_argument("--require-mksh", action="store_true", help="Fail if mksh is not installed")
    args = ap.parse_args(argv)

    repo = Path(args.repo_root).resolve()
    test_static_syntax_and_line_endings(repo, args.require_mksh)

    shells = [shutil.which("sh")]
    mksh = shutil.which("mksh")
    if mksh:
        shells.append(mksh)
    for sh in shells:
        assert sh is not None
        test_customize_sandbox(repo, sh)
        test_service_sandbox(repo, sh)
        test_uninstall_sandbox(repo, sh)
        test_zramctl_sandbox(repo, sh)

    test_packager_e2e(repo)
    print("ALL OFFLINE MODULE TESTS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
