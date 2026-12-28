#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Installer script for ace5pro_lz4kds (PKR110 / GKI 6.6.118-android15-8-4k).

# Allow overriding host paths during offline CI sandbox tests.
: "${LZ4KDS_ROOT_PREFIX:=}"
: "${LZ4KDS_UNAME_R:=$(uname -r 2>/dev/null)}"
: "${LZ4KDS_PAGESIZE:=$(getconf PAGESIZE 2>/dev/null || echo 4096)}"
: "${LZ4KDS_MEMINFO:=${LZ4KDS_ROOT_PREFIX}/proc/meminfo}"
: "${LZ4KDS_VENDOR_ZSMALLOC:=${LZ4KDS_ROOT_PREFIX}/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko}"
: "${LZ4KDS_MODULES_DIR:=${LZ4KDS_ROOT_PREFIX}/data/adb/modules}"
: "${LZ4KDS_METADATA_DIR:=${LZ4KDS_ROOT_PREFIX}/metadata}"
: "${LZ4KDS_KSUD:=${LZ4KDS_ROOT_PREFIX}/data/adb/ksu/bin/ksud}"
: "${LZ4KDS_DEVICE_MODEL:=$(getprop ro.product.model 2>/dev/null)}"
: "${LZ4KDS_DEVICE_NAME:=$(getprop ro.product.vendor.device 2>/dev/null)}"

MODID="ace5pro_lz4kds"
STOCK_ZSMALLOC_REAL="/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko"
CONF_FILE="$MODPATH/preinit/preinit.conf"
KO_FILE="$MODPATH/preinit/oplus_bsp_hybridswap_zram.ko"
OLD_CONF="$LZ4KDS_MODULES_DIR/$MODID/preinit/preinit.conf"

lz_valid_algo() {
	case "$1" in
	lz4kds|lz4kd|lz4|zstd|lzo|lzo-rle|lz4hc|842|lz4k|zstdn|zstdn_o|off) return 0 ;;
	*) return 1 ;;
	esac
}

lz_detect_default_size_mb() {
	if [ ! -r "$LZ4KDS_MEMINFO" ]; then
		echo 0
		return 0
	fi
	awk '
		$1 == "MemTotal:" {
			kb = $2 + 0
			if (kb > 20971520)      print 24576
			else if (kb > 13631488) print 16384
			else if (kb > 9437184)  print 12288
			else if (kb > 6291456)  print 8192
			else                    print 0
			found = 1
			exit
		}
		END { if (!found) print 0 }
	' "$LZ4KDS_MEMINFO" 2>/dev/null
}

lz_write_preinit_conf() {
	_sz="$1"
	_alg="$2"
	{
		echo "# SPDX-License-Identifier: GPL-2.0-only"
		echo "# Managed by ace5pro_lz4kds (reuse stock zsmalloc, Fail-Closed fallback to vendor.modprobe)"
		echo "insmod $STOCK_ZSMALLOC_REAL"
		if [ -n "$_sz" ] && [ "$_sz" != "0" ]; then
			echo "insmod oplus_bsp_hybridswap_zram.ko zram_size_mb=$_sz zram_algo=$_alg"
		else
			echo "insmod oplus_bsp_hybridswap_zram.ko zram_algo=$_alg"
		fi
	} >"$CONF_FILE.tmp" && mv "$CONF_FILE.tmp" "$CONF_FILE"
}

ui_print "=============================================="
ui_print " Ace 5 Pro LZ4KDS (LZ4KD + SDDC) ZRAM 侧载模块"
ui_print " 模块 ID: $MODID | 纯源码 CI 构建 (GPL-2.0-only)"
ui_print "=============================================="

# 1. Hard environment gates (Fail-Closed before touching preinit)
if [ "$KSU" != "true" ]; then
	abort "! 仅支持 KernelSU / SukiSU 环境（依赖内核 preinit 最早接管机制）"
fi

if [ "$KSU_LATE_LOAD" = "1" ] || [ "$KSU_RUNTIME_MODE" = "late-load" ]; then
	abort "! 检测到 KernelSU 处于 late-load 模式：preinit 不可用，无法在 vendor.modprobe 之前接管 ZRAM"
fi

if [ "$ARCH" != "arm64" ]; then
	abort "! 不支持的架构: $ARCH（仅支持 arm64）"
fi

if [ "$LZ4KDS_PAGESIZE" != "4096" ]; then
	abort "! 不支持的内核页大小: ${LZ4KDS_PAGESIZE}B（仅支持 4K 页）"
fi

case "$LZ4KDS_UNAME_R" in
	6.6.118-android15-8-*)
		ui_print "- 内核 KMI 校验通过: $LZ4KDS_UNAME_R"
		;;
	*)
		abort "! 内核 KMI 不匹配: $LZ4KDS_UNAME_R（仅适配 6.6.118-android15-8-*）"
		;;
esac

if [ ! -f "$LZ4KDS_VENDOR_ZSMALLOC" ]; then
	abort "! 未找到原厂驱动: $LZ4KDS_VENDOR_ZSMALLOC（无法安全复用原厂 zsmalloc）"
fi

if [ ! -f "$KO_FILE" ]; then
	abort "! 安装包不完整：缺少 preinit/oplus_bsp_hybridswap_zram.ko"
fi

# 2. Device / metadata / bootcount advisories
if [ -n "$LZ4KDS_DEVICE_MODEL" ] && [ "$LZ4KDS_DEVICE_MODEL" != "PKR110" ]; then
	ui_print "! 警告：当前机型为 $LZ4KDS_DEVICE_MODEL（$LZ4KDS_DEVICE_NAME），本模块专为 PKR110 (Ace 5 Pro) 校验，跨机型风险自负"
fi

if [ -d "$LZ4KDS_METADATA_DIR" ]; then
	META_AVAIL_KB=$(df -k "$LZ4KDS_METADATA_DIR" 2>/dev/null | awk 'NR==2 {print $4}')
	case "$META_AVAIL_KB" in
		""|*[!0-9]*) ;;
		*)
			if [ "$META_AVAIL_KB" -lt 10240 ]; then
				ui_print "! 警告：/metadata 剩余空间仅 $((META_AVAIL_KB / 1024)) MiB（KernelSU preinit 需保留 8 MiB 余量，可能同步失败）"
			else
				ui_print "- /metadata 剩余空间: $((META_AVAIL_KB / 1024)) MiB（充裕）"
			fi
			;;
	esac
fi

if [ -x "$LZ4KDS_KSUD" ]; then
	PREINIT_STAT=$("$LZ4KDS_KSUD" module preinit status 2>/dev/null || true)
	case "$PREINIT_STAT" in
		*disabled*)
			ui_print "! 警告：KernelSU preinit 当前处于熔断禁用态（$PREINIT_STAT）"
			ui_print "  确认安全后请手动执行: ksud module preinit reset"
			;;
	esac
fi

# 3. Conflict & coexistence checks (non-destructive warnings)
for other in lz4kds lz4kds_sidecar op13_zram_extend; do
	if [ -d "$LZ4KDS_MODULES_DIR/$other" ] && \
	   [ ! -f "$LZ4KDS_MODULES_DIR/$other/disable" ] && \
	   [ ! -f "$LZ4KDS_MODULES_DIR/$other/remove" ]; then
		ui_print "! 检测到互斥的 ZRAM 侧载模块 [$other] 处于启用状态！"
		ui_print "  请先在管理器中禁用或卸载 [$other] 再重启，避免双模块竞争 preinit"
	fi
done

if [ -d "$LZ4KDS_MODULES_DIR/menghua_ace5pro" ] && \
   [ ! -f "$LZ4KDS_MODULES_DIR/menghua_ace5pro/disable" ] && \
   [ ! -f "$LZ4KDS_MODULES_DIR/menghua_ace5pro/remove" ]; then
	ui_print "- 检测到梦华工具箱 [menghua_ace5pro]：建议关闭工具箱内 ZRAM 开关（待 V3.1.0 自动让渡）"
fi

# 4. Preserve user preinit config on upgrade, or apply 1:1 RAM-aligned default size
FINAL_SIZE=""
FINAL_ALGO="lz4kds"
PRESERVED=0

if [ -r "$OLD_CONF" ]; then
	OLD_SZ=$(sed -n 's/.*zram_size_mb=\([0-9][0-9]*\).*/\1/p' "$OLD_CONF" 2>/dev/null | head -n 1)
	OLD_ALG=$(sed -n 's/.*zram_algo=\([A-Za-z0-9_-][A-Za-z0-9_-]*\).*/\1/p' "$OLD_CONF" 2>/dev/null | head -n 1)
	if [ -n "$OLD_ALG" ] && lz_valid_algo "$OLD_ALG"; then
		FINAL_ALGO="$OLD_ALG"
		PRESERVED=1
	fi
	case "$OLD_SZ" in
		""|*[!0-9]*) ;;
		0)
			FINAL_SIZE=0
			PRESERVED=1
			;;
		*)
			if [ "$OLD_SZ" -ge 512 ] && [ "$OLD_SZ" -le 65536 ]; then
				FINAL_SIZE="$OLD_SZ"
				PRESERVED=1
			fi
			;;
	esac
fi

if [ "$PRESERVED" = "1" ]; then
	[ -n "$FINAL_SIZE" ] || FINAL_SIZE=0
	ui_print "- 覆盖升级：保留原有配置 zram_size_mb=$FINAL_SIZE zram_algo=$FINAL_ALGO"
else
	FINAL_SIZE=$(lz_detect_default_size_mb)
	[ -n "$FINAL_SIZE" ] || FINAL_SIZE=0
	if [ "$FINAL_SIZE" != "0" ]; then
		ui_print "- 默认容量按本机物理运存 1:1 对齐: ${FINAL_SIZE} MiB + ${FINAL_ALGO}"
	else
		ui_print "- 默认配置: 沿用原厂容量 + ${FINAL_ALGO}"
	fi
fi

lz_write_preinit_conf "$FINAL_SIZE" "$FINAL_ALGO" || abort "! 写入 preinit.conf 失败"

# 5. Permissions (runner.c requires root:root & non-group/other-writable for preinit files)
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/preinit" 0 0 0755
set_perm "$CONF_FILE" 0 0 0644
set_perm "$KO_FILE" 0 0 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/zramctl.sh" 0 0 0755

ui_print "- 权限已对齐，ksud 将在安装收尾自动同步 preinit 到 /metadata"
ui_print "- 状态与调参: sh /data/adb/modules/$MODID/zramctl.sh status"
ui_print "- 卸载或禁用模块后重启即 100% 还原原厂 ZRAM"
