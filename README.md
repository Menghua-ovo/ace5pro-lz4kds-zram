# ace5pro-lz4kds-zram

一加 Ace 5 Pro（`PKR110` / `SM8750` / GKI `6.6.118-android15-8-4k`）纯开源 **LZ4KDS（LZ4KD + SDDC）** ZRAM 内存压缩侧载模块（KernelSU 模块 ID：`ace5pro_lz4kds`）。

- **许可证**：`GNU GPL-2.0-only`（见 [LICENSE](LICENSE)）
- **定位**：独立开源仓库、纯源码 GitHub Actions 可重现构建、严禁入库任何预编译或原厂闭源 `.ko`；与 [ace5pro-menghua-tool](https://github.com/Menghua-ovo/ace5pro-menghua-tool) 保持风险边界隔离与友好共存。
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
- [ ] **阶段 L2**：KernelSU `preinit` 侧载封装、失败自动回退原厂与防循环保护
- [ ] **阶段 L3**：Ace 5 Pro 真机冷启动、下游 3 模块零报错、`sddc_stat`、`zram-bench` 与梦华工具箱共存验收
- [ ] **阶段 L4**：首个正式版发布并反哺 `ace5pro-menghua-tool V3.1.0`

---

## 风险与免责声明

- 本项目替换内核内存压缩子系统驱动，**仅面向已解锁 Bootloader 且运行 KernelSU 的一加 Ace 5 Pro（PKR110 / `6.6.118-android15-8-4k`）**。
- 跨机型或跨内核小版本强行刷入可能导致卡开机、数据异常或系统不稳定；刷入前请务必做好备份并保留回退方案。
- 本项目按 `GNU GPL-2.0-only` 提供，不附带任何明示或暗示担保，使用风险由使用者自行承担。
