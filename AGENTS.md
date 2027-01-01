# `ace5pro-lz4kds-zram` 仓库开发与安全红线

- **仓库定位**：一加 Ace 5 Pro（`PKR110` / `SM8750` / ColorOS 15–17 / GKI `6.6-android15-8-4k`）独立开源 `LZ4KDS`（LZ4KD + SDDC）ZRAM 内存压缩侧载模块（KernelSU 模块 ID：`ace5pro_lz4kds`）。
- **许可证**：`GNU GPL-2.0-only`（完整保留上游 OPPO/OnePlusOSS、Huawei HiSilicon、Crystal HybridSwap / `whitewhale0612` / `Wcoom`、`jkHXQ (codxe)`、`tanxue0118` 版权与致谢）。

## 不可触碰的工程红线

1. **纯源码可重现构建，严禁入库二进制**：
   - 严禁向本仓库提交任何 `.ko`（包括原厂 `oplus_bsp_zsmalloc.ko`、自编 `oplus_bsp_hybridswap_zram.ko`）或 `.zip` 产物；
   - 所有发布产物必须由 GitHub Actions 从本仓源码在 `OnePlusOSS` SM8750 GKI `6.6.118` 内核树上实时编译产出。
2. **双向符号与 ABI 硬门禁（`tools/verify_zram_ko.py`）**：
   - `vermagic` KMI 必须匹配构建树 `vermagic_kmi`（`6.6.118-android15-8`，同分支兼容 ColorOS 15/16/17 `6.6.<n>-android15-8`）；
   - `.gnu.linkonce.this_module == 0x600`（`init_module == 0x188`、`cleanup_module == 0x5b8`）；
   - kCFI（`init_module - 4 == 0x36b1c5a6`）、`.note.gnu.property` PAC=1、栈金丝雀偏移 `== 1568`；
   - 全部导入符号必须匹配 `src/pkr110.symvers`（且已彻底解耦随系统改名的 `zs_lookup_class_index*` 外部导入，双变体共同仅依赖 `vmlinux` + `oplus_bsp_zsmalloc` 稳定 `_oplus` 符号，通吃 ColorOS 15/16 `6.6.89`、ColorOS `16.0.10.500` 混合 ABI `6.6.118` 与 ColorOS 17 `6.6.118+`，且 `__versions` CRC 全量非零并通过零 `zs_lookup_class_index*` 断言）；
   - 全部 7 个下游必需导出符号必须存在于 `__ksymtab`/`__ksymtab_gpl` 且 `__kcrctab`/`__kcrctab_gpl` CRC 与 `src/pkr110_exports.json`（C17）及 `src/pkr110_exports_6689.json`（C15/C16）100% 匹配，安装期只读解析机内下游模块 `__versions` CRC 自动选包（未知/矛盾 Fail-Closed 拒装）。
3. **Fail-Closed 防变砖原则（阶段 L2）**：
   - 仅运行内存侧载，绝不修改任何系统分区；
   - 直接复用机内原厂 `/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko`；
   - 加载失败自动回退原厂 `/vendor_dlkm/lib/modules/oplus_bsp_hybridswap_zram.ko`，结合 KSU `preinit` 连续失败熔断与 `boot_id` 校验。
4. **协同边界**：
   - 与 `menghua-tempo`（**梦华萤律**，原「梦华工具箱」`ace5pro-menghua-tool`）保持独立仓库职责隔离：本仓面向不装整套主力模块、仅需轻量单独使用 `lz4kds` ZRAM 压缩的一加 Ace 5 Pro（`PKR110`）用户；主力模块梦华萤律在 `PKR110` 上内置了同源单开关 `lz4kds` 侧载（跨机型物理硬锁），双端同时存在时梦华萤律自动让渡（`ZRAM_APPLY_RC=7` 防双加载）；
   - **双语文档与更新日志规范**：`README.md` 默认英文、`README_CN.md` 保留完整简体中文（顶部互链），后续所有 GitHub Release Notes 与更新日志均采用英文在前 + 简体中文的双语格式；
   - 未经梦华sensei明确确认，严禁 `git commit` / `git push` / 打 Tag / 刷机 / 重启。
