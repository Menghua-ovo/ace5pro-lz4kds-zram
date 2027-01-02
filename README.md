<div align="center">

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/repo-hero-en-dark.svg" />
    <img src="assets/repo-hero-en-light.svg" width="100%" alt="Ace 5 Pro LZ4KDS ZRAM" />
  </picture>
</p>

<p><b>English · <a href="README_CN.md">简体中文</a></b></p>

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/wing-inline-dark.svg" />
    <img src="assets/wing-inline-light.svg" width="18" height="14" alt="" />
  </picture>
  <b>Menghua Tempo Ecosystem · Standalone Pure-Source LZ4KDS + SDDC ZRAM Sideload Module for OnePlus Ace 5 Pro (PKR110)</b>
</p>

<p>Standalone KernelSU <code>preinit</code> ZRAM compression module (ID: <code>ace5pro_lz4kds</code>) built for <code>PKR110</code> / <code>SM8750</code> / ColorOS 15–17 (GKI <code>6.6-android15-8-4k</code>, including ColorOS 16.0.10.500 hybrid ABI <code>6.6.118</code>). Built purely from source in GitHub Actions with unified imports, dual C17/C16 export-CRC variants, and a seven-gate ELF/ABI/CRC verifier. Automatically selects the matching variant by inspecting on-device stock downstream module CRCs and reuses stock <code>zsmalloc</code> without shipping any proprietary binaries.</p>

<p>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest"><img src="https://img.shields.io/github/v/release/Menghua-ovo/ace5pro-lz4kds-zram?style=flat-square&logo=github&label=Release&color=0969da" alt="Latest Release" /></a>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases"><img src="https://img.shields.io/github/downloads/Menghua-ovo/ace5pro-lz4kds-zram/total?style=flat-square&logo=github&label=Downloads&color=2ea44f" alt="Total Downloads" /></a>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/stargazers"><img src="https://img.shields.io/github/stars/Menghua-ovo/ace5pro-lz4kds-zram?style=flat-square&logo=github&label=Stars&color=e3b341" alt="GitHub Stars" /></a>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/blob/main/LICENSE"><img src="https://img.shields.io/github/license/Menghua-ovo/ace5pro-lz4kds-zram?style=flat-square&label=License&color=6e7681" alt="License" /></a>
</p>

<p>
  <img src="https://img.shields.io/badge/Device-OnePlus%20Ace%205%20Pro-eb0028?style=flat-square&logo=oneplus&logoColor=white" alt="Device" />
  <img src="https://img.shields.io/badge/Kernel-GKI%206.6%20android15--8-FCC624?style=flat-square&logo=linux&logoColor=black" alt="GKI 6.6 android15-8" />
  <img src="https://img.shields.io/badge/Root-KernelSU%20preinit-4c8bf5?style=flat-square&logo=android&logoColor=white" alt="KernelSU preinit" />
  <img src="https://img.shields.io/badge/ColorOS-15%E2%80%9317-0969da?style=flat-square" alt="ColorOS 15-17" />
</p>

<p>
  <a href="https://qm.qq.com/q/8QIkbbEARG"><img src="https://img.shields.io/badge/Project%20MHT%20QQ%20Group-1139289736-12B7F5?style=flat-square&logo=qq&logoColor=white" alt="QQ Group: Project MHT (1139289736)" /></a>
</p>

<p>
  <a href="#key-features--safety-design">Features &amp; Safety</a> ·
  <a href="#on-device-pkr110-benchmarks-512-mib-real-swap-corpus">Benchmarks</a> ·
  <a href="#usage--cli-diagnostics">CLI Usage</a> ·
  <a href="#upstream-credits--gpl-compliance">Credits</a> ·
  <a href="#related-projects">Related Projects</a> ·
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest">Download Latest</a>
</p>

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/wing-divider-dark.svg" />
    <img src="assets/wing-divider-light.svg" width="100%" alt="" />
  </picture>
</p>

</div>

> [!IMPORTANT]
> **Device Scope & "Standalone vs. Menghua Tempo Built-in" (Choose One)**:
> - **Strictly locked to PKR110**: This standalone module (`ace5pro_lz4kds`, `v1.1.2`) targets **OnePlus Ace 5 Pro (`PKR110` / GKI `6.6-android15-8-4k` + KernelSU with native `preinit`) only**. Do not force-flash on other devices. Each ZIP bundles both ColorOS 17 (`c17`) and ColorOS 15/16 (`c16`, covering both `6.6.89` and `16.0.10.500` hybrid ABI `6.6.118`) variants and routes automatically by read-only ELF CRC inspection (unknown/conflicting CRCs fail closed).
> - **Pick one, not both**: Built for Ace 5 Pro users who want **lightweight standalone `lz4kds` ZRAM compression without installing the full suite**. If you already use [**Menghua Tempo (`Menghua-ovo/menghua-tempo`)**](https://github.com/Menghua-ovo/menghua-tempo), it includes the same-source single-toggle `lz4kds` engine, live `sddc_stat` telemetry, and one-click restore—**do not install both**. If both are present, Menghua Tempo automatically yields (`ZRAM_APPLY_RC=7`) to prevent double loading.

- **License**: `GNU GPL-2.0-only` (see [LICENSE](LICENSE))
- **Build model**: Reproducible pure-source GitHub Actions CI builds; zero prebuilt or proprietary vendor `.ko` binaries tracked in Git.
- **Target kernel baseline**: GKI `6.6.<n>-android15-8-*-4k` (Android 15–17 / ColorOS 15–17 stock builds, AArch64 4K pages, LLVM + kCFI + PAC/SCS + `BTF_MODULES`).

---

## Key Features & Safety Design

1. **Pure-Source CI Build + Seven-Gate ELF/ABI/CRC Verifier** ([tools/verify_zram_ko.py](tools/verify_zram_ko.py)):
   - Validates `vermagic` KMI, `.gnu.linkonce.this_module == 0x600` (`init=0x188`, `exit=0x5b8`), kCFI prefix `0x36b1c5a6`, `.note.gnu.property` PAC flag, and stack canary offset `1568`.
   - **Upstream isolation**: Depends solely on `vmlinux` + on-device stock `oplus_bsp_zsmalloc.ko` (zero extra vendor module coupling during early `preinit`).
   - **Bidirectional CRC & `zs_lookup_class_index*` decoupling**: Decoupled from the version-drifting `zs_lookup_class_index` / `zs_lookup_class_index_oplus` export. A single Kbuild produces unified imports, then aligns C17 (`src/pkr110_exports.json`) and C15/C16 (`src/pkr110_exports_6689.json`) downstream export CRCs, passing full `__versions` verification, bit-exact validation of all 7 required downstream exports (`__kcrctab`), and zero-`zs_lookup_class_index*` import assertions. Covers ColorOS 15/16 (`6.6.89`), ColorOS `16.0.10.500` hybrid ABI (`6.6.118`), and ColorOS 17 (`6.6.118+`), keeping `oplus_bsp_zram_opt`, `oplus_exit_mm_optimize`, and `oplus_bsp_fg_protect` cleanly attached.
2. **ColorOS 15–17 Anti-Downgrade Hardening**:
   - Extends `lz4kds_nodegrade` to guard against vendor/cloud overrides to `lz4`, `lz4k`, `zstd`, `zstdn`, `zstdn_o`, `lzo`, and `lzo-rle`, while keeping runtime manual override open via `echo 0 > /sys/module/oplus_bsp_hybridswap_zram/parameters/lz4kds_nodegrade`.
3. **Stock `kcompressd` Alignment**:
   - Preserves `kcompressd_enabled` and `schedule_bio_write` exports with exact CRCs while keeping `kcompressd_enable=0` by default (matching PKR110 stock `nr_kcompressd=0`) to avoid unverified async writeback races with SDDC.
4. **Native KernelSU `preinit` Takeover + Fail-Closed Stock Fallback**:
   - Runs before SELinux policy load and `vendor.modprobe`: loads stock `/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko`, then loads our `oplus_bsp_hybridswap_zram.ko`.
   - Any load or codec/IO self-test failure cleanly aborts so `vendor.modprobe` falls back to stock `oplus_bsp_hybridswap_zram.ko` ~0.5s later, backed by KernelSU 3.0.1's 3-boot circuit breaker (`ksud module preinit status|reset`).
   - First install auto-aligns ZRAM size 1:1 with physical RAM (12 GB → `12288 MiB`, 16 GB → `16384 MiB`), upgrades preserve custom settings, and uninstalling cleans all `/metadata/*/ksu/preinit/ace5pro_lz4kds` copies and refreshes `ksud initrc`.

---

## On-Device PKR110 Benchmarks (512 MiB Real Swap Corpus)

Measured on OnePlus Ace 5 Pro (`PKR110` / ColorOS 17 / `6.6.118-android15-8-4k`) using `whitewhale0612/zram-bench` (`mkcorpus` + 4-thread direct random-read `fio`) on an identical 512 MiB real `zram0` swap corpus:

<table>
  <thead>
    <tr>
      <th align="left">Algorithm</th>
      <th align="center">512 MiB Write</th>
      <th align="center">Physical RAM Used</th>
      <th align="center">Ratio (<code>orig/comp</code>)</th>
      <th align="center">4K RandRead / Latency</th>
      <th align="center">16K RandRead / Latency</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><code>lz4</code> (stock default)</td>
      <td align="center">307 MiB/s</td>
      <td align="center">208.4 MiB</td>
      <td align="center">2.523x</td>
      <td align="center">3930.9 MiB/s / 3.68 µs</td>
      <td align="center">5040.9 MiB/s / 12.12 µs</td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><code>zstdn_o</code> (ColorOS high-comp)</td>
      <td align="center">121 MiB/s</td>
      <td align="center">164.2 MiB</td>
      <td align="center">3.216x</td>
      <td align="center">1920.3 MiB/s / 7.83 µs</td>
      <td align="center">2299.6 MiB/s / 26.85 µs</td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><code>lz4kd</code> (LZ4KD)</td>
      <td align="center">278 MiB/s</td>
      <td align="center">205.9 MiB</td>
      <td align="center">2.552x</td>
      <td align="center"><strong>4420.3 MiB/s / 3.24 µs</strong></td>
      <td align="center"><strong>5779.3 MiB/s / 10.51 µs</strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><strong><code>lz4kds</code> (LZ4KD + SDDC)</strong></td>
      <td align="center"><strong>235 MiB/s</strong></td>
      <td align="center"><strong>147.8 MiB</strong></td>
      <td align="center"><strong>3.570x</strong></td>
      <td align="center"><strong>3222.0 MiB/s / 4.57 µs</strong></td>
      <td align="center"><strong>3979.0 MiB/s / 15.41 µs</strong></td>
    </tr>
  </tbody>
</table>

- vs. stock `zstdn_o`: **10.0% less physical RAM**, **+94% faster writes**, **+67.8% / +73.0% higher 4K/16K random-read throughput**, and **-41.6% / -42.6% lower latency**.
- vs. stock `lz4`: **29.1% less physical RAM** with only `+0.89 µs` 4K read latency delta; real-world daily compression ratio reaches **5.04x** with `conversion_failures=0` and `decode_failures=0`.

---

## Usage & CLI Diagnostics

After flashing and rebooting, use the bundled `zramctl.sh` CLI to inspect `sddc_stat` / `mm_stat` / downstream module status or safely tune ZRAM size and algorithm (`awk` is used for 64-bit arithmetic to avoid `mksh` 32-bit overflow):

```sh
# Check runtime status, preinit sync state, downstream holders, and sddc_stat
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh status

# Update size/algorithm (--reboot writes preinit.conf and syncs /metadata for next boot)
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh size 16G lz4kds --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh algo lz4kd --reboot

# Restore 1:1 RAM-aligned default (12G->12288 MiB, 16G->16384 MiB) or stock default
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh auto --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh off
```

> **Coexistence with Menghua Tempo (`Menghua-ovo/menghua-tempo`)**: Menghua Tempo automatically detects `ace5pro_lz4kds`, yields ZRAM management (`ZRAM_APPLY_RC=7`), and displays live `sddc_stat`. If you prefer all-in-one WebUI control, simply enable ZRAM and select `lz4kds` inside Menghua Tempo instead of flashing this standalone package.

---

## Upstream Credits & GPL Compliance

This repository provides PKR110 integration, hardening, and reproducible pure-source CI packaging. Core algorithms and driver foundations come from the following open-source projects (refer to per-file headers for full copyright and SPDX notices):

<table>
  <thead>
    <tr>
      <th align="left">Component</th>
      <th align="left">Upstream Project / Author</th>
      <th align="left">License</th>
      <th align="left">Path in Repo</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><code>oplus_bsp_hybridswap_zram</code> skeleton / HybridSwap / <code>kcompressd</code></td>
      <td><a href="https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8750">OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8750</a> (<code>oneplus/sm8750_b_16.0.0_oneplus_ace5_pro</code>)</td>
      <td><code>GPL-2.0-only</code> / Dual BSD/GPL</td>
      <td><code>src/hybridswap/</code>, <code>src/kcompressd.*</code>, <code>src/zram_drv.*</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>LZ4KD codec &amp; delta compression</td>
      <td>Huawei Technologies Co., Ltd. (HiSilicon)</td>
      <td><code>BSD-3-Clause OR GPL-2.0</code></td>
      <td><code>src/lz4kd/</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>Crystal SDDC similar-page deduplication &amp; benchmarks</td>
      <td><a href="https://github.com/whitewhale0612/android_kernel_common_oneplus_sm8750-C16">whitewhale0612/android_kernel_common_oneplus_sm8750-C16</a>, <a href="https://github.com/Wcoom/oneplus_sm8750_kernel">Wcoom/oneplus_sm8750_kernel</a>, <a href="https://github.com/whitewhale0612/zram-bench">whitewhale0612/zram-bench</a></td>
      <td><code>GPL-2.0-or-later</code> / <code>GPL-2.0</code></td>
      <td><code>src/sddc/</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>OPLUS <code>hybridswap_zram</code> compatibility layer (<code>zcomp</code>/<code>zram_drv</code> hooks, <code>crystal_sddc_compat.h</code>, selftest)</td>
      <td><a href="https://github.com/jkHXQ/RMX5010-lz4kds-zram">jkHXQ/RMX5010-lz4kds-zram</a> (codxe)</td>
      <td><code>GPL-2.0</code> / <code>GPL-2.0-or-later</code></td>
      <td><code>src/zcomp.*</code>, <code>src/zram_drv.*</code>, <code>src/crystal_sddc_compat.h</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>Sideload verification &amp; KSU <code>preinit</code> practices</td>
      <td><a href="https://github.com/tanxue0118/lz4kds">tanxue0118/lz4kds</a></td>
      <td><code>GPL-2.0</code></td>
      <td>Reference</td>
    </tr>
  </tbody>
</table>

---

## Development Milestones

- [x] **Stage L0**: Read-only discovery of stock PKR110 ZRAM topology, 312 import symbols, and 7 downstream export CRCs.
- [x] **Stage L1**: Pure-source repository setup, anti-downgrade & `kcompressd` hardening, seven-gate ELF/ABI/CRC verifier, and GitHub Actions CI.
- [x] **Stage L2**: KernelSU `preinit` packaging, fail-closed stock fallback, bootloop guard, offline sandbox tests, and allowlisted ZIP packager.
- [x] **Stage L3**: On-device PKR110 verification (`0.91s` preinit / `20ms` takeover), 3 downstream holders attached cleanly, 512 MiB four-algorithm benchmarks, and clean uninstall restore.
- [x] **Stage L4**: `v1.0.0` release and integration into [**Menghua Tempo**](https://github.com/Menghua-ovo/menghua-tempo) (`V3.1.0+` built-in, `V3.2.0+` single-toggle engine).
- [x] **Stage L5 (`v1.1.0`)**: Expanded support across ColorOS 15/16/17 with automatic downstream CRC variant selection (verified on ColorOS 16 `PKR110_16.0.7.200` / `6.6.89` and ColorOS 17 `6.6.118`).
- [x] **Stage L6 (`v1.1.1`)**: Decoupled `zs_lookup_class_index*` external import to natively support ColorOS `16.0.10.500` hybrid ABI (`6.6.118` zsmalloc + C16 downstream CRCs) with unified single-pass CI builds.
- [x] **Stage L7 (`v1.1.2`)**: Fixed ColorOS RAM Expansion (`HybridSwap`) fault-out `-EIO` (`hybridswap_fault_out` in `zram_read_page`), hardened `HybridSwap × crystal_sddc` slot/LRU isolation (`zram_test_skip`, `hybridswap_sddc_untrack_locked`, unbroken `zram_write_page`/`zram_free_page` slot locks, `IS_ERR_VALUE` OOM guard in `move_to_zram`), eliminated `disksize_store` selftest UAF and `crystal_sddc_stop`/`init_lock` AB-BA deadlock (`sddc_lifecycle_lock -> init_lock`), added `hybridswap_exit()`/`kcompressd_exit()` cleanup, and pinned upstream CI kernel repos to immutable commit SHAs.

<div align="center">
<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/wing-divider-dark.svg" />
    <img src="assets/wing-divider-light.svg" width="100%" alt="" />
  </picture>
</p>
<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/tempo-eco-badge-dark.svg" />
    <img src="assets/tempo-eco-badge-light.svg" height="28" alt="Menghua Tempo Ecosystem" />
  </picture>
</p>
</div>

## Related Projects

<table>
  <thead>
    <tr>
      <th align="left">Repository</th>
      <th align="left">Scope &amp; Role</th>
      <th align="left">Notes / Coexistence</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/menghua-tempo"><strong><code>menghua-tempo</code></strong></a></td>
      <td><strong>Primary Suite</strong> · Menghua Tempo</td>
      <td>All-in-one OPLUS/OnePlus charging &amp; system tuning module (<strong>tailored for Ace 5 Pro</strong>): Rust daemon + 5-KMI <code>cvchg.ko</code> + 5+20 WebUI &amp; companion App, including built-in single-toggle <code>lz4kds</code> on <code>PKR110</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-dtbo-tweaker"><strong><code>ace5pro-dtbo-tweaker</code></strong></a></td>
      <td><strong>Offline DTBO Tool</strong> · Tempo DTBO (<code>PKR110</code> only)</td>
      <td>On-device DTBO hardware unlocker: 5A PPS, 7A UFCS, SuperVOOC steps, and dual-mode OC (≤144 Hz / 218 Hz), AVB-safe. Optional companion; <strong>never relock BL after flashing</strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram"><strong><code>ace5pro-lz4kds-zram</code></strong></a> (this repo)</td>
      <td><strong>Standalone ZRAM</strong> · <code>v1.1.2</code> (<code>PKR110</code> only)</td>
      <td>Pure-source GPL-2.0 <code>LZ4KDS + SDDC</code> KSU <code>preinit</code> module (ColorOS 15–17 incl. <code>16.0.10.500</code> hybrid ABI); choose either this or Menghua Tempo's built-in option (<code>rc=7</code> auto-yield)</td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-pps5a-ko"><strong><code>ace5pro-pps5a-ko</code></strong></a></td>
      <td><strong>Research Archive</strong> (EOL · <code>v0.4</code>)</td>
      <td>Early reversible 5A PPS kernel PoC for stock 3A DTBO; use Menghua Tempo Hook G for daily use; <strong>never load alongside <code>cvchg.ko</code></strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/Ace5Pro-Touch-Module"><code>Ace5Pro-Touch-Module</code></a></td>
      <td><strong>Archived</strong> (EOL · <code>V1.1.1</code>)</td>
      <td>Early standalone touch sampling rate module, merged into <code>menghua-tempo</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-dtbo-charging-tweaker"><code>ace5pro-dtbo-charging-tweaker</code></a></td>
      <td><strong>Archived</strong> (EOL · <code>v1.0.0</code>)</td>
      <td>Early charging-only DTBO tweaker, superseded by <code>ace5pro-dtbo-tweaker</code></td>
    </tr>
  </tbody>
</table>

---

## Feedback & Community

- **Maintainer**: GitHub [**@Menghua-ovo**](https://github.com/Menghua-ovo) / Coolapk [**@使一颗心免于哀伤_**](https://www.coolapk.com/u/2890594)
- **Bug Reports**: Please attach `uname -r`, your ColorOS build version, and full output of `sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh status`.
- **Community**: QQ Group [**Project MHT**](https://qm.qq.com/q/8QIkbbEARG) (`1139289736`)

---

## Disclaimer

- This project replaces the kernel ZRAM compression driver and is strictly intended for **bootloader-unlocked OnePlus Ace 5 Pro (`PKR110` / ColorOS 15–17 / `6.6.<n>-android15-8-*-4k`) running KernelSU**.
- Force-flashing on unsupported devices or mismatched kernels may cause boot loops or instability. Always keep a backup and recovery path ready.
- Provided **"AS-IS"** under `GNU GPL-2.0-only` without warranty of any kind. Use at your own risk.
