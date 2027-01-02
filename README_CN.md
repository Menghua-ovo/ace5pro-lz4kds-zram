<div align="center">

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/repo-hero-zh-dark.svg" />
    <img src="assets/repo-hero-zh-light.svg" width="100%" alt="Ace 5 Pro LZ4KDS ZRAM" />
  </picture>
</p>

<p><b><a href="README.md">English</a> · 简体中文</b></p>


<p><b>仅面向一加 Ace 5 Pro（<code>PKR110</code> / ColorOS 15–17）的独立 <code>lz4kds</code> 内存压缩模块。</b><br />同一份 512 MiB 换出内存仅占 <b>147.8 MiB</b>（比原厂 <code>lz4</code> 的 208.4 MiB 节省 <b>29.1%</b> 物理内存），同时保持 <b>235 MiB/s</b> 高速写入，纯源码开源编译，卸载重启即恢复原厂。</p>

<!-- 核心徽章与交流群 -->
<p>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest"><img height="20" src="https://img.shields.io/github/v/release/Menghua-ovo/ace5pro-lz4kds-zram?style=flat-square&logo=github&label=Release&color=0969da&cacheSeconds=300" alt="Latest Release" /></a>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases"><img height="20" src="https://img.shields.io/github/downloads/Menghua-ovo/ace5pro-lz4kds-zram/total?style=flat-square&logo=github&label=Downloads&color=2ea44f&cacheSeconds=300" alt="Total Downloads" /></a>
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/stargazers"><img height="20" src="https://img.shields.io/github/stars/Menghua-ovo/ace5pro-lz4kds-zram?style=flat-square&logo=github&label=Stars&color=e3b341&cacheSeconds=300" alt="GitHub Stars" /></a>
  <img height="20" src="https://img.shields.io/badge/Only-OnePlus%20Ace%205%20Pro%20(KSU%20preinit)-eb0028?style=flat-square&logo=oneplus&logoColor=white" alt="Device" />
  <a href="https://qm.qq.com/q/8QIkbbEARG"><img height="20" src="https://img.shields.io/badge/%E6%A2%A6%E5%8D%8E%E8%90%A4%E5%BE%8B%C2%B7%E7%8E%A9%E6%9C%BA%E4%BA%A4%E6%B5%81%E7%BE%A4-1139289736-12B7F5?style=flat-square&logo=qq&logoColor=white" alt="QQ 群：梦华萤律 · 玩机开源交流群（1139289736）" /></a>
</p>

<!-- 页内快速导航 -->
<p>
  <a href="#先看这里我该装这个还是梦华萤律">二选一说明</a> ·
  <a href="#pkr110-真机实测对比512-mib-真实换出内存">实测对比图</a> ·
  <a href="#模块使用与诊断cli">CLI 使用</a> ·
  <a href="#内核安全设计与校验细节">内核与校验细节</a> ·
  <a href="#上游来源与致谢完整-gpl-合规链">上游致谢</a> ·
  <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest">下载最新版本</a>
</p>

<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/wing-divider-dark.svg" />
    <img src="assets/wing-divider-light.svg" width="100%" alt="" />
  </picture>
</p>

</div>

## 先看这里：我该装这个还是梦华萤律？

<table>
  <thead>
    <tr>
      <th align="left">你的使用场景</th>
      <th align="left">推荐选择（二选一，无需同时装）</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><strong>已安装或准备安装主力模块「梦华萤律」</strong></td>
      <td>👉 直接在 <a href="https://github.com/Menghua-ovo/menghua-tempo"><strong>梦华萤律</strong></a> WebUI「功能 → ZRAM 内存压缩」中打开内置 <code>lz4kds</code> 开关即可（同源驱动 + 图形化实时监控），<strong>无需下载本独立模块</strong>。</td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><strong>不想装充电/综合调校，只需要单独的内存压缩</strong></td>
      <td>👉 前往 <a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram/releases/latest"><strong>本仓库 Releases 下载独立版 ZIP</strong></a>，在支持原生 <code>preinit</code> 的 KernelSU 刷入并重启即可（仅限一加 Ace 5 Pro <code>PKR110</code>，通吃 ColorOS 15 / 16 / 17）。</td>
    </tr>
  </tbody>
</table>

> [!NOTE]
> 若误将两者同时刷入，梦华萤律会自动检测并让渡给本独立模块（`ZRAM_APPLY_RC=7`），绝不重复加载，零冲突安全共存。

---

## PKR110 真机实测对比（512 MiB 真实换出内存）

在一加 Ace 5 Pro（`PKR110` / ColorOS 17 / `6.6.118-android15-8-4k`）上，使用 `whitewhale0612/zram-bench` 对同一份 512 MiB 真实 `zram0` 换出样本实测：

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench-compare-zh-dark.svg" />
    <img src="assets/bench-compare-zh-light.svg" width="100%" alt="LZ4KDS 物理内存占用（208.4 MiB 降至 147.8 MiB）与写入速度对比" />
  </picture>
</p>

<table>
  <thead>
    <tr>
      <th align="left">算法</th>
      <th align="center">512 MiB 写入</th>
      <th align="center">实际占物理 RAM</th>
      <th align="center">压缩比 (<code>orig/comp</code>)</th>
      <th align="center">4K 随机读 / 延迟</th>
      <th align="center">16K 随机读 / 延迟</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><code>lz4</code>（原厂默认）</td>
      <td align="center">307 MiB/s</td>
      <td align="center">208.4 MiB</td>
      <td align="center">2.523x</td>
      <td align="center">3930.9 MiB/s / 3.68 µs</td>
      <td align="center">5040.9 MiB/s / 12.12 µs</td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><code>zstdn_o</code>（ColorOS 高压缩）</td>
      <td align="center">121 MiB/s</td>
      <td align="center">164.2 MiB</td>
      <td align="center">3.216x</td>
      <td align="center">1920.3 MiB/s / 7.83 µs</td>
      <td align="center">2299.6 MiB/s / 26.85 µs</td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><code>lz4kd</code>（LZ4KD）</td>
      <td align="center">278 MiB/s</td>
      <td align="center">205.9 MiB</td>
      <td align="center">2.552x</td>
      <td align="center"><strong>4420.3 MiB/s / 3.24 µs</strong></td>
      <td align="center"><strong>5779.3 MiB/s / 10.51 µs</strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><strong><code>lz4kds</code>（LZ4KD + SDDC）</strong></td>
      <td align="center"><strong>235 MiB/s</strong></td>
      <td align="center"><strong>147.8 MiB</strong></td>
      <td align="center"><strong>3.570x</strong></td>
      <td align="center"><strong>3222.0 MiB/s / 4.57 µs</strong></td>
      <td align="center"><strong>3979.0 MiB/s / 15.41 µs</strong></td>
    </tr>
  </tbody>
</table>

- 相比原厂 `lz4`：**物理内存从 `208.4 MiB` 降至 `147.8 MiB`（直省 29.1%）**，4K 读取延迟仅增加 `0.89 µs`，日常综合压缩比可达 **5.04x**；
- 相比系统高压 `zstdn_o`：**内存再省 10.0%**，且写入速度快 **+94%**、4K 随机读延迟降低 **-41.6%**。

---

## 模块使用与诊断（CLI）

刷入模块并重启后（首次安装默认按 12G→`12288 MiB`、16G→`16384 MiB` 1:1 对齐物理运存），可通过内置 `zramctl.sh` 查看状态或调整容量/算法：

```sh
# 查看运行态、preinit 同步状态、下游 3 模块挂载与 sddc_stat
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh status

# 切换容量/算法（加 --reboot 表示写配置并同步 /metadata，重启生效）
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh size 16G lz4kds --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh algo lz4kd --reboot

# 恢复 1:1 运存对齐默认或恢复原厂默认
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh auto --reboot
sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh off
```

---

## 内核安全设计与校验细节

- **许可证与构建模型**：`GNU GPL-2.0-only`（见 [LICENSE](LICENSE)），100% 纯源码 GitHub Actions 可重现构建，不打包任何原厂闭源 `.ko`；目标基线 GKI `6.6.<n>-android15-8-*-4k`（LLVM + kCFI + PAC/SCS + `BTF_MODULES`）。
1. **七重 ELF/ABI/CRC 硬门禁**（[tools/verify_zram_ko.py](tools/verify_zram_ko.py)）：
   - 逐项核验 `vermagic` KMI、`this_module == 0x600`（`init=0x188`、`exit=0x5b8`）、kCFI `0x36b1c5a6`、`.note.gnu.property` PAC 置位与栈金丝雀偏移 `1568`；
   - 仅依赖 `vmlinux` + 机内原厂 `oplus_bsp_zsmalloc.ko`，彻底解耦 `zs_lookup_class_index*` 外部导入依赖；单次编译产出 C17 与 C15/C16 双下游导出 CRC 变体（7 个下游符号 `__kcrctab` 逐比特校验），安装期自动路由（未知/矛盾 Fail-Closed 拒装），通吃 ColorOS 15 / 16 / `16.0.10.500` 混合 ABI / 17。
2. **防云控静默降级与 Fail-Closed 回退**：
   - `lz4kds_nodegrade` 拦截系统脚本覆写回 `lz4`/`zstdn_o` 等低压缩或高延迟算法（支持写 `0` 手动放行）；
   - 默认保持 `kcompressd_enable=0` 对齐 PKR110 原厂运行态，避免异步写回竞态；任何加载或编解码自检失败约 0.5 秒自动无损回退系统 `vendor.modprobe` 原厂驱动，并配齐 KernelSU 3 次启动失败熔断。

---

## 上游来源与致谢（完整 GPL 合规链）

本项目为面向一加 Ace 5 Pro（PKR110）的适配、加固与纯源码 CI 工程集成，核心算法与驱动骨架均源自以下开源项目与作者，版权与许可证以各源文件头部声明为准：

<table>
  <thead>
    <tr>
      <th align="left">组件</th>
      <th align="left">原作者 / 上游项目</th>
      <th align="left">许可证</th>
      <th align="left">本仓位置</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><code>oplus_bsp_hybridswap_zram</code> 驱动骨架 / HybridSwap / <code>kcompressd</code></td>
      <td><a href="https://github.com/OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8750">OnePlusOSS/android_kernel_modules_and_devicetree_oneplus_sm8750</a>（<code>oneplus/sm8750_b_16.0.0_oneplus_ace5_pro</code>）</td>
      <td><code>GPL-2.0-only</code> / Dual BSD/GPL</td>
      <td><code>src/hybridswap/</code>, <code>src/kcompressd.*</code>, <code>src/zram_drv.*</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>LZ4KD 编解码与 Delta 压缩算法</td>
      <td>Huawei Technologies Co., Ltd. (HiSilicon)</td>
      <td><code>BSD-3-Clause OR GPL-2.0</code></td>
      <td><code>src/lz4kd/</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>Crystal SDDC 相似页去重与增量状态机 / 基准测试</td>
      <td><a href="https://github.com/whitewhale0612/android_kernel_common_oneplus_sm8750-C16">whitewhale0612/android_kernel_common_oneplus_sm8750-C16</a>、<a href="https://github.com/Wcoom/oneplus_sm8750_kernel">Wcoom/oneplus_sm8750_kernel</a>、<a href="https://github.com/whitewhale0612/zram-bench">whitewhale0612/zram-bench</a></td>
      <td><code>GPL-2.0-or-later</code> / <code>GPL-2.0</code></td>
      <td><code>src/sddc/</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>OPLUS <code>hybridswap_zram</code> 适配层（<code>zcomp</code>/<code>zram_drv</code> 接点、<code>crystal_sddc_compat.h</code>、自检）</td>
      <td><a href="https://github.com/jkHXQ/RMX5010-lz4kds-zram">jkHXQ/RMX5010-lz4kds-zram</a>（codxe）</td>
      <td><code>GPL-2.0</code> / <code>GPL-2.0-or-later</code></td>
      <td><code>src/zcomp.*</code>, <code>src/zram_drv.*</code>, <code>src/crystal_sddc_compat.h</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td>侧载取证、符号门禁与 KSU 进阶工程实践参考</td>
      <td><a href="https://github.com/tanxue0118/lz4kds">tanxue0118/lz4kds</a></td>
      <td><code>GPL-2.0</code></td>
      <td>设计参考</td>
    </tr>
  </tbody>
</table>

---

## 开发进度

- [x] **阶段 L0**：PKR110 真机原厂 ZRAM 依赖拓扑、312 条导入符号与 7 条导出符号精确 CRC 只读勘探
- [x] **阶段 L1**：独立仓搭建、ColorOS 17 防降级与 `kcompressd` 安全加固、七重 ELF/ABI/CRC 硬门禁与纯源码 CI 工作流
- [x] **阶段 L2**：KernelSU `preinit` 侧载封装、失败自动回退原厂、防循环保护、离线沙箱自测与 CI 白名单打包
- [x] **阶段 L3**：Ace 5 Pro 真机冷启动（`0.91s` preinit / `20ms` 接管）、下游 3 模块零报错、`sddc_stat`、四算法 512 MiB 基准、CLI 同步与 `disable/enable` 清理还原全绿验收
- [x] **阶段 L4**：首个正式版（`v1.0.0`）发版并反哺主力模块 **梦华萤律**（原 `ace5pro-menghua-tool`，自 `V3.1.0` 首次内置、`V3.2.0+` 升级为 `PKR110` 专属单开关算法驱动一体化）
- [x] **阶段 L5（`v1.1.0`）**：扩展 ColorOS 15 / 16 / 17 全系官包支持（CI 同树增量编译产出 `c17` 与 `c16` 双导入/导出 CRC 变体均过七重门禁与 `__versions` 符号隔离断言，安装期纯 POSIX ELF64 解析按本机下游符号 CRC 自动选包，未知/矛盾 Fail-Closed 拒装，自适应精简下游拓扑；已在 ColorOS 16 `PKR110_16.0.7.200` / `6.6.89-android15-8-4k` 真机实测加载 `lz4kds` 与 `sddc_stat` 通过）
- [x] **阶段 L6（`v1.1.1`）**：彻底解耦 `zs_lookup_class_index*` 外部导入依赖，改为单次编译产出统一导入表，原生通吃 ColorOS 15/16（`6.6.89`）、ColorOS `16.0.10.500` 混合 ABI（`6.6.118` `zsmalloc` + C16 下游导出 CRC）与 ColorOS 17（`6.6.118+`）
- [x] **阶段 L7（`v1.1.2`）**：根治 ColorOS 内存拓展（`HybridSwap`）换出页读回 `-EIO`（`zram_read_page` 锁内补齐 `hybridswap_fault_out`），补齐 `HybridSwap × crystal_sddc` 双向隔离与 LRU 同步（跳过 SDDC 槽、不可回退点摘 LRU、消除 `zram_write_page` 持槽锁中途解锁与 `zram_free_page` 释放竞态、`move_to_zram` 拦截 `IS_ERR_VALUE` 防 OOM 崩溃），修复 `disksize_store` 自检 UAF 并统一 `sddc_lifecycle_lock -> init_lock` 锁序根治 AB-BA 死锁，补齐 `hybridswap_exit()` / `kcompressd_exit()` 卸载清理，并将 CI 上游内核仓锁定至不可变 40 位 commit SHA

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
    <img src="assets/tempo-eco-badge-light.svg" height="28" alt="梦华萤律生态 · 独立内核压缩模块" />
  </picture>
</p>
</div>

## 关联项目

生态开源仓库分工一览（选谁不踩坑）：

<table>
  <thead>
    <tr>
      <th align="left">仓库</th>
      <th align="left">定位与适用范围</th>
      <th align="left">说明 / 协作与互斥规则</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/menghua-tempo"><strong><code>menghua-tempo</code></strong></a></td>
      <td><strong>综合主力入口</strong> · 梦华萤律</td>
      <td><strong>梦华萤律</strong>（原梦华 Ace 5 Pro 工具箱）：欧加系充电管理与系统调校模块（<strong>一加 Ace 5 Pro 深度定制</strong>）；Rust 静态主控 + 5-KMI <code>cvchg.ko</code> + <code>5+20</code> 页 WebUI 与「萤律」APK，在 <code>PKR110</code> 上已内置同源单开关 <code>lz4kds</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-dtbo-tweaker"><strong><code>ace5pro-dtbo-tweaker</code></strong></a></td>
      <td><strong>离线分区工具</strong> · 萤律 DTBO（仅 <code>PKR110</code>）</td>
      <td><strong>萤律 DTBO</strong>：硬件级修改 Ace 5 Pro DTBO 解锁满血 5A PPS、公版 UFCS 7A、SuperVOOC 阶梯与双模式刷新率超频（标准 ≤144Hz 免守护 / 超限 AD296 真物理 218Hz），免禁 AVB。<strong>日常非必装</strong>，与主仓双向协同；<strong>刷后严禁回锁 BL</strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-lz4kds-zram"><strong><code>ace5pro-lz4kds-zram</code></strong></a>（本仓）</td>
      <td><strong>独立 ZRAM 侧载仓</strong> · <code>v1.1.2</code>（仅 <code>PKR110</code>）</td>
      <td>纯源码 CI 编译 GPL-2.0 <code>LZ4KDS + SDDC</code> KSU <code>preinit</code> 模块（ColorOS 15/16/17 双变体 CRC 自动选包）；面向<strong>只需轻量独立 ZRAM 压缩</strong>的 Ace 5 Pro 用户，与梦华萤律内置单开关 <strong>二选一（<code>rc=7</code> 自动让渡不双加载）</strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-pps5a-ko"><strong><code>ace5pro-pps5a-ko</code></strong></a></td>
      <td><strong>研究归档</strong>（停更 · <code>v0.4</code>）</td>
      <td>原厂 3A DTBO 免改分区 5A PPS 早期 25 项可逆写入 PoC 实证归档（日常请直接用梦华萤律 Hook G）；<strong>严禁与梦华萤律 <code>cvchg.ko</code> 或上游 <code>op13-cvchg</code> 同时加载</strong></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/Ace5Pro-Touch-Module"><code>Ace5Pro-Touch-Module</code></a></td>
      <td><strong>历史归档</strong>（停更 · <code>V1.1.1</code>）</td>
      <td>早期独立触控采样率模块，功能已并入 <code>menghua-tempo</code></td>
    </tr>
  </tbody>
  <tbody>
    <tr>
      <td><a href="https://github.com/Menghua-ovo/ace5pro-dtbo-charging-tweaker"><code>ace5pro-dtbo-charging-tweaker</code></a></td>
      <td><strong>历史归档</strong>（停更 · <code>v1.0.0</code>）</td>
      <td>早期仅充电 DTBO 修改工具，已由 <strong>萤律 DTBO</strong>（<code>ace5pro-dtbo-tweaker</code>）取代</td>
    </tr>
  </tbody>
</table>

---

## 反馈与交流

- **开发与维护**：GitHub [**@Menghua-ovo**](https://github.com/Menghua-ovo) / 酷安 [**@使一颗心免于哀伤_**](https://www.coolapk.com/u/2890594)。
- **提 Issue**：请附带 `uname -r`、ColorOS 版本以及 `sh /data/adb/modules/ace5pro_lz4kds/zramctl.sh status` 的完整输出。
- **开源玩机交流群**：QQ 群 [**梦华萤律 · 玩机开源交流群（Project MHT）**](https://qm.qq.com/q/8QIkbbEARG)（群号 `1139289736`）— 梦华个人多项目综合交流群，群文件已按机型独立分区（含梦华萤律 / 欧加系、小新平板 Pro GT `TB710FU` 等），欢迎反馈问题、交流使用经验。

---

## 风险与免责声明

- 本项目替换内核内存压缩子系统驱动，**仅面向已解锁 Bootloader 且运行 KernelSU 的一加 Ace 5 Pro（PKR110 / ColorOS 15–17 / `6.6.<n>-android15-8-*-4k`）**。
- 跨机型或跨内核小版本强行刷入可能导致卡开机、数据异常或系统不稳定；刷入前请务必做好备份并保留回退方案。
- 本项目按 `GNU GPL-2.0-only` 提供，不附带任何明示或暗示担保，使用风险由使用者自行承担。
