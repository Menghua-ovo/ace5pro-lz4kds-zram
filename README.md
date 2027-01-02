<div align="center">

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/repo-hero-en-dark.svg" />
    <img src="assets/repo-hero-en-light.svg" width="100%" alt="Ace 5 Pro LZ4KDS ZRAM" />
  </picture>
</p>

<p><b>English · <a href="README_CN.md">简体中文</a></b></p>


<p><b>Standalone <code>lz4kds</code> ZRAM memory compression module exclusively for OnePlus Ace 5 Pro (<code>PKR110</code> / ColorOS 15–17).</b><br />Compresses a real 512 MiB swap corpus down to <b>147.8 MiB</b> (saving <b>29.1%</b> physical RAM vs. stock <code>lz4</code>'s 208.4 MiB) while sustaining <b>235 MiB/s</b> fast writes. Built 100% from open source; uninstall and reboot to restore stock.</p>

<p>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest"><img height="20" src="https://img.shields.io/github/v/release/Menghua-ovo/ace5pro-lz4kds-zram?style=flat-square&logo=github&label=Release&color=0969da&cacheSeconds=300" alt="Latest Release" /></a>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases"><img height="20" src="https://img.shields.io/github/downloads/Menghua-ovo/ace5pro-lz4kds-zram/total?style=flat-square&logo=github&label=Downloads&color=2ea44f&cacheSeconds=300" alt="Total Downloads" /></a>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/stargazers"><img height="20" src="https://img.shields.io/github/stars/Menghua-ovo/ace5pro-lz4kds-zram?style=flat-square&logo=github&label=Stars&color=e3b341&cacheSeconds=300" alt="GitHub Stars" /></a>
  <img height="20" src="https://img.shields.io/badge/Only-OnePlus%20Ace%205%20Pro%20(KSU%20preinit)-eb0028?style=flat-square&logo=oneplus&logoColor=white" alt="Device" />
  <a href="https://qm.qq.com/q/8QIkbbEARG"><img height="20" src="https://img.shields.io/badge/Project%20MHT%20QQ%20Community-1139289736-12B7F5?style=flat-square&logo=qq&logoColor=white" alt="QQ Community: Project MHT (1139289736)" /></a>
</p>

<p>
  <a href="#choose-one-standalone-vs-menghua-tempo-built-in">Choose One</a> ·
  <a href="#on-device-pkr110-benchmarks-512-mib-real-swap-corpus">Benchmarks</a> ·
  <a href="#usage--cli-diagnostics">CLI Usage</a> ·
  <a href="#kernel-safety--verification-details">Kernel &amp; Verification</a> ·
  <a href="#upstream-credits--gpl-compliance">Credits</a> ·
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest">Download Latest</a>
</p>

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/wing-divider-dark.svg" />
    <img src="assets/wing-divider-light.svg" width="100%" alt="" />
  </picture>
</p>

</div>

## Choose One: Standalone vs. Menghua Tempo Built-in

<table>
  <thead>
    <tr>
      <th align="left">Your Setup</th>
      <th align="left">Recommended Option (Pick One — Do Not Install Both)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><strong>Already using (or planning to use) Menghua Tempo</strong></td>
      <td>👉 Simply turn on the built-in <code>lz4kds</code> toggle under <em>Features → ZRAM Compression</em> in <a href="https://github.com/Menghua-ovo/menghua-tempo"><strong>Menghua Tempo</strong></a> (same driver + live WebUI telemetry). <strong>You do not need this standalone package.</strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><strong>Only want lightweight ZRAM compression (no charging suite)</strong></td>
      <td>👉 Download the standalone ZIP from <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest"><strong>Releases</strong></a> and flash in KernelSU with native <code>preinit</code> (OnePlus Ace 5 Pro <code>PKR110</code> only, ColorOS 15 / 16 / 17).</td>
    </tr>
  </tbody>
</table>

> [!NOTE]
> If both modules happen to be installed simultaneously, Menghua Tempo automatically yields ZRAM control (`ZRAM_APPLY_RC=7`) to prevent double loading.

---

## On-Device PKR110 Benchmarks (512 MiB Real Swap Corpus)

Measured on OnePlus Ace 5 Pro (`PKR110` / ColorOS 17 / `6.6.118-android15-8-4k`) using `whitewhale0612/zram-bench` on an identical 512 MiB real `zram0` swap corpus:

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench-compare-en-dark.svg" />
    <img src="assets/bench-compare-en-light.svg" width="100%" alt="LZ4KDS physical RAM usage (208.4 MiB down to 147.8 MiB) and write throughput trade-off" />
  </picture>
</p>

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

- vs. stock `lz4`: **Physical RAM drops from `208.4 MiB` to `147.8 MiB` (-29.1%)** with only `+0.89 µs` 4K read latency delta; real-world daily compression ratio reaches **5.04x**.
- vs. stock `zstdn_o`: **10.0% less physical RAM**, **+94% faster writes**, and **-41.6% lower 4K random-read latency**.

---

## Usage & CLI Diagnostics

After flashing and rebooting (first install auto-aligns ZRAM size 1:1 with physical RAM: 12 GB → `12288 MiB`, 16 GB → `16384 MiB`), use `zramctl.sh` to inspect status or adjust size/algorithm:

```sh
# Check runtime status, preinit sync state, downstream holders, and sddc_stat
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh status

# Update size/algorithm (--reboot writes preinit.conf and syncs /metadata for next boot)
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh size 16G lz4kds --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh algo lz4kd --reboot

# Restore 1:1 RAM-aligned default or stock default
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh auto --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh off
```

---

## Kernel Safety & Verification Details

- **License & Build Model**: `GNU GPL-2.0-only` (see [LICENSE](LICENSE)), reproducible pure-source GitHub Actions CI builds with zero proprietary vendor `.ko` binaries; targets GKI `6.6.<n>-android15-8-*-4k` (LLVM + kCFI + PAC/SCS + `BTF_MODULES`).
1. **Seven-Gate ELF/ABI/CRC Verifier** ([tools/verify_zram_ko.py](tools/verify_zram_ko.py)):
   - Validates `vermagic` KMI, `.gnu.linkonce.this_module == 0x600` (`init=0x188`, `exit=0x5b8`), kCFI `0x36b1c5a6`, `.note.gnu.property` PAC flag, and stack canary offset `1568`.
   - Depends solely on `vmlinux` + on-device stock `oplus_bsp_zsmalloc.ko` (decoupled from `zs_lookup_class_index*`); builds dual C17 and C15/C16 export-CRC variants (bit-exact `__kcrctab` check on all 7 downstream exports) and routes automatically at install time across ColorOS 15 / 16 / `16.0.10.500` hybrid ABI / 17.
2. **Anti-Downgrade & Fail-Closed Stock Fallback**:
   - `lz4kds_nodegrade` blocks vendor/cloud scripts from silently reverting to `lz4` / `zstdn_o` (write `0` to override manually).
   - Keeps `kcompressd_enable=0` by default to match PKR110 stock runtime; any load or self-test failure aborts cleanly so `vendor.modprobe` falls back to stock ~0.5s later, backed by KernelSU's 3-boot circuit breaker.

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
- **Community**: QQ Group [**Project MHT · Menghua Modding Community**](https://qm.qq.com/q/8QIkbbEARG) (`1139289736`) — multi-project open-source & Android modding group (Menghua Tempo / Oplus, TB710FU, and more)

---

## Disclaimer

- This project replaces the kernel ZRAM compression driver and is strictly intended for **bootloader-unlocked OnePlus Ace 5 Pro (`PKR110` / ColorOS 15–17 / `6.6.<n>-android15-8-*-4k`) running KernelSU**.
- Force-flashing on unsupported devices or mismatched kernels may cause boot loops or instability. Always keep a backup and recovery path ready.
- Provided **"AS-IS"** under `GNU GPL-2.0-only` without warranty of any kind. Use at your own risk.
