# ace5pro-lz4kds-zram

一加 Ace 5 Pro（`PKR110` / `SM8750` / GKI `6.6.118-android15-8-4k`）纯开源 **LZ4KDS（LZ4KD + SDDC）** ZRAM 内存压缩侧载模块（KernelSU 模块 ID：`ace5pro_lz4kds`）。

- **许可证**：`GNU GPL-2.0-only`（见 [LICENSE](LICENSE)）
- **定位**：独立开源仓库、纯源码 GitHub Actions 可重现构建、严禁入库任何预编译或原厂闭源 `.ko`。
  - > **版本形态提示**：完整整合版（含 WebUI 开关、`sddc_stat` 实时监控与一键禁用还原）将内置于 [**ace5pro-menghua-tool V3.1.0+**](https://github.com/Menghua-ovo/ace5pro-menghua-tool)；本独立仓（`ace5pro_lz4kds`）面向**仅需纯 ZRAM 侧载**的用户，并与梦华工具箱保持自动让渡与零冲突共存。
- **目标内核基线**：`6.6.118-android15-8-*-4k`（Android 15–17 / ColorOS 15–17，AArch64 4K 页，LLVM + kCFI + PAC/SCS + BTF_MODULES）。

---

## 核心特性与安全设计

1. **纯源码 CI 构建 + 七重 ELF/ABI/CRC 硬门禁**（[tools/verify_zram_ko.py](tools/verify_zram_ko.py)）：
   - `vermagic` KMI 匹配、`this_module == 0x600`（`init=0x188`、`exit=0x5b8`）、kCFI `0x36b1c5a6`、`.note.gnu.property` PAC 置位、栈金丝雀偏移 `1568`；
   - **上游依赖隔离**：仅依赖 `vmlinux` + 机内原厂 `oplus_bsp_zsmalloc.ko`（零额外 vendor KO 依赖，避免 `preinit` 阶段与显示/DRM 模块加载顺序冲突）；
   - **双向 CRC 校验**：全量 `__versions` 导入 CRC 校验 + **全部 7 个下游必需导出符号 `__kcrctab` CRC 逐比特校验**，确保原厂 `oplus_bsp_zram_opt`、`oplus_exit_mm_optimize`、`oplus_bsp_fg_protect` 零报错挂载。
2. **ColorOS 15–17 防算法静默降级加固**：
   - 相比上游仅拦截 `lz4` 的策略，本仓将 `lz4kds_nodegrade` 扩展覆盖 `lz4`/`lz4k`/`zstd`/`zstdn`/`zstdn_o`/`lzo`/`lzo-rle`，防止系统脚本或云控覆写主算法；同时保留运行期 `0 > /sys/module/oplus_bsp_hybridswap_zram/parameters/lz4kds_nodegrade` 手动放行切换口。
3. **对齐 PKR110 原厂 `kcompressd` 默认行为**：
   - 保留 `kcompressd_enabled` 与 `schedule_bio_write` 导出符号与精确 CRC，默认关闭 `kcompressd` 后台线程（`kcompressd_enable=0`，对齐 PKR110 原厂运行态 `nr_kcompressd=0`），避免未验证的异步写回与 SDDC 产生竞态。
4. **KernelSU 原生 `preinit` 最早接管 + Fail-Closed 自动回退**：
   - `preinit/preinit.conf` 在 SELinux 策略加载与 `vendor.modprobe` 之前同步执行：直接复用机内原厂 `/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko`（零原厂二进制打包），再加载本模块自编 `oplus_bsp_hybridswap_zram.ko`；
   - 任一步加载或编解码自检失败时 `preinit` 自动中止本模块，约 0.5 秒后由系统 `vendor.modprobe` 无损回退原厂驱动；叠加 KernelSU 3.0.1 内置连续 3 次启动失败熔断（`ksud module preinit status|reset`）与关机充电/安全模式自动跳过；
   - 首次安装默认按本机物理运存 **1:1 对齐 ZRAM 容量**（12GB→`12288 MiB`，16GB→`16384 MiB`），覆盖升级保留用户自定义配置；卸载清理全部 `/metadata/*/ksu/preinit/ace5pro_lz4kds` 并刷新 `ksud initrc refresh`，重启即 100% 还原原厂。

---

## PKR110 真机实测基准（512 MiB 真实换出内存样本）

在一加 Ace 5 Pro（`PKR110` / ColorOS 17 / `6.6.118-android15-8-4k`）上，使用 `whitewhale0612/zram-bench` 的 `mkcorpus` + `fio`（4 线程直接随机读）对同一份 512 MiB 真实 `zram0` 换出样本实测对比：

| 算法 | 512 MiB 写入 | 实际占物理 RAM | 压缩比 (`orig/comp`) | 4K 随机读 / 延迟 | 16K 随机读 / 延迟 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| `lz4`（原厂默认） | 307 MiB/s | 208.4 MiB | 2.523x | 3930.9 MiB/s / 3.68 µs | 5040.9 MiB/s / 12.12 µs |
| `zstdn_o`（ColorOS 高压缩） | 121 MiB/s | 164.2 MiB | 3.216x | 1920.3 MiB/s / 7.83 µs | 2299.6 MiB/s / 26.85 µs |
| `lz4kd`（LZ4KD） | 278 MiB/s | 205.9 MiB | 2.552x | **4420.3 MiB/s / 3.24 µs** | **5779.3 MiB/s / 10.51 µs** |
| **`lz4kds`（LZ4KD + SDDC）** | **235 MiB/s** | **147.8 MiB** | **3.570x** | **3222.0 MiB/s / 4.57 µs** | **3979.0 MiB/s / 15.41 µs** |

- 相比原厂 `zstdn_o`：**物理内存再省 10.0%**，写入快 **+94%**，4K/16K 随机读吞吐高 **+67.8% / +73.0%**、平均延迟降 **-41.6% / -42.6%**；
- 相比原厂 `lz4`：**物理内存暴省 29.1%**，4K 延迟仅增加 `0.89 µs`；开机日常使用实测综合压缩比可达 **5.04x**，`conversion_failures=0` / `decode_failures=0`。

---

## 模块使用与诊断（CLI）

刷入模块并重启后，可通过内置 `zramctl.sh` 查看 `sddc_stat`/`mm_stat`/自检码/下游 3 模块状态，或安全调整容量与算法（大整数全程使用 `awk` 防 `mksh` 32 位溢出）：

```sh
# 查看运行态、preinit 同步状态、下游 3 模块挂载与 sddc_stat
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh status

# 切换容量/算法（加 --reboot 表示仅写配置并同步 /metadata，重启生效）
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh size 16G lz4kds --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh algo lz4kd --reboot

# 恢复 1:1 运存对齐默认（12G->12288 MiB, 16G->16384 MiB）或恢复原厂默认
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh auto --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh off
```

> **与 `ace5pro-menghua-tool` 共存提示**：若当前使用工具箱 `V3.0.1`，建议关闭工具箱内 ZRAM 接管开关以避免双端重复配置；工具箱 `V3.1.0+` 将把 `ace5pro_lz4kds` 纳入自动让渡白名单并展示 `sddc_stat`（同时提供零侵入内置合体版，已安装本独立模块时会自动让渡并禁止双加载）。

---

## 上游来源与致谢（完整 GPL 合规链）

本项目为面向一加 Ace 5 Pro（PKR110）的适配、加固与纯源码 CI 工程集成，核心算法与驱动骨架均源自以下开源项目与作者，版权与许可证以各源文件头部声明为准：

| 组件 | 原作者 / 上游项目 | 许可证 | 本仓位置 |
| :--- | :--- | :--- | :--- |
| `oplus_bsp_hybridswap_zram` 驱动骨架 / HybridSwap / `kcompressd` | [OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8750](https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8750)（`oneplus/sm8750_b_16.0.0_oneplus_ace5_pro`） | `GPL-2.0-only` / Dual BSD/GPL | `src/hybridswap/`, `src/kcompressd.*`, `src/zram_drv.*` |
| LZ4KD 编解码与 Delta 压缩算法 | Huawei Technologies Co., Ltd. (HiSilicon) | `BSD-3-Clause OR GPL-2.0` | `src/lz4kd/` |
| Crystal SDDC 相似页去重与增量状态机 / 基准测试 | [whitewhale0612/android_kernel_common_oneplus_sm8750-C16](https://github.com/whitewhale0612/android_kernel_common_oneplus_sm8750-C16)、[Wcoom/oneplus_sm8750_kernel](https://github.com/Wcoom/oneplus_sm8750_kernel)、[whitewhale0612/zram-bench](https://github.com/whitewhale0612/zram-bench) | `GPL-2.0-or-later` / `GPL-2.0` | `src/sddc/` |
| OPLUS `hybridswap_zram` 适配层（`zcomp`/`zram_drv` 接点、`crystal_sddc_compat.h`、自检） | [jkHXQ/RMX5010-lz4kds-zram](https://github.com/jkHXQ/RMX5010-lz4kds-zram)（codxe） | `GPL-2.0` / `GPL-2.0-or-later` | `src/zcomp.*`, `src/zram_drv.*`, `src/crystal_sddc_compat.h` |
| 侧载取证、符号门禁与 KSU 进阶工程实践参考 | [tanxue0118/lz4kds](https://github.com/tanxue0118/lz4kds) | `GPL-2.0` | 设计参考 |

---

## 开发进度

- [x] **阶段 L0**：PKR110 真机原厂 ZRAM 依赖拓扑、312 条导入符号与 7 条导出符号精确 CRC 只读勘探
- [x] **阶段 L1**：独立仓搭建、ColorOS 17 防降级与 `kcompressd` 安全加固、七重 ELF/ABI/CRC 硬门禁与纯源码 CI 工作流
- [x] **阶段 L2**：KernelSU `preinit` 侧载封装、失败自动回退原厂、防循环保护、离线沙箱自测与 CI 白名单打包（待 L3 真机验收后发版）
- [x] **阶段 L3**：Ace 5 Pro 真机冷启动（`0.91s` preinit / `20ms` 接管）、下游 3 模块零报错、`sddc_stat`、四算法 512 MiB 基准、CLI 同步与 `disable/enable` 清理还原全绿验收
- [x] **阶段 L4**：首个正式版（`v1.0.0`）发版并反哺 `ace5pro-menghua-tool V3.1.0`

---

## 风险与免责声明

- 本项目替换内核内存压缩子系统驱动，**仅面向已解锁 Bootloader 且运行 KernelSU 的一加 Ace 5 Pro（PKR110 / `6.6.118-android15-8-4k`）**。
- 跨机型或跨内核小版本强行刷入可能导致卡开机、数据异常或系统不稳定；刷入前请务必做好备份并保留回退方案。
- 本项目按 `GNU GPL-2.0-only` 提供，不附带任何明示或暗示担保，使用风险由使用者自行承担。
