#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Installer script for ace5pro_lz4kds (PKR110 / ColorOS 15-17 / GKI 6.6-android15-8-4k).

# Allow overriding host paths during offline CI sandbox tests.
: "${LZ4KDS_ROOT_PREFIX:=}"
: "${LZ4KDS_UNAME_R:=$(uname -r 2>/dev/null)}"
: "${LZ4KDS_PAGESIZE:=$(getconf PAGESIZE 2>/dev/null || echo 4096)}"
: "${LZ4KDS_MEMINFO:=${LZ4KDS_ROOT_PREFIX}/proc/meminfo}"
: "${LZ4KDS_VENDOR_MODULES_DIR:=${LZ4KDS_ROOT_PREFIX}/vendor_dlkm/lib/modules}"
: "${LZ4KDS_VENDOR_ZSMALLOC:=${LZ4KDS_VENDOR_MODULES_DIR}/oplus_bsp_zsmalloc.ko}"
: "${LZ4KDS_MODULES_DIR:=${LZ4KDS_ROOT_PREFIX}/data/adb/modules}"
: "${LZ4KDS_METADATA_DIR:=${LZ4KDS_ROOT_PREFIX}/metadata}"
: "${LZ4KDS_KSUD:=${LZ4KDS_ROOT_PREFIX}/data/adb/ksu/bin/ksud}"
: "${LZ4KDS_DEVICE_MODEL:=$(getprop ro.product.model 2>/dev/null)}"
: "${LZ4KDS_DEVICE_NAME:=$(getprop ro.product.vendor.device 2>/dev/null)}"

MODID="ace5pro_lz4kds"
STOCK_ZSMALLOC_REAL="/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko"
CONF_FILE="$MODPATH/preinit/preinit.conf"
KO_FILE="$MODPATH/preinit/oplus_bsp_hybridswap_zram.ko"
KO_C17_SRC="$MODPATH/lib/oplus_bsp_hybridswap_zram_c17.ko"
KO_C16_SRC="$MODPATH/lib/oplus_bsp_hybridswap_zram_c16.ko"
VARIANT_FILE="$MODPATH/ko_variant"
OLD_CONF="$LZ4KDS_MODULES_DIR/$MODID/preinit/preinit.conf"

lz_kmi_supported() {
	case "$1" in
	6.6.[0-9]*-android15-8-*)
		_mid=${1#6.6.}
		_mid=${_mid%%-android15-8-*}
		case "$_mid" in
		""|*[!0-9]*) return 1 ;;
		*) return 0 ;;
		esac
		;;
	*) return 1 ;;
	esac
}

lz_valid_algo() {
	case "$1" in
	lz4kds|lz4kd|lz4|zstd|lzo|lzo-rle|lz4hc|842|lz4k|zstdn|zstdn_o|off) return 0 ;;
	*) return 1 ;;
	esac
}

# Read-only ELF64 __versions parser (pure POSIX od + awk, zero binary dependencies).
lz_probe_versions_ko() {
	[ -r "$1" ] || return 1
	od -An -tx1 -v "$1" 2>/dev/null | awk '
		BEGIN {
			for (i = 0; i < 16; i++) {
				c = substr("0123456789abcdef", i + 1, 1)
				H[c] = i
				H[toupper(c)] = i
			}
			n = 0
		}
		{
			for (i = 1; i <= NF; i++) {
				t = $i
				if (length(t) == 2) {
					B[n++] = H[substr(t, 1, 1)] * 16 + H[substr(t, 2, 1)]
				}
			}
		}
		function u16(o) { return B[o] + B[o + 1] * 256 }
		function u32(o) { return B[o] + B[o + 1] * 256 + B[o + 2] * 65536 + B[o + 3] * 16777216 }
		function u64(o) { return u32(o) + u32(o + 4) * 4294967296 }
		function cstr(o, lim,   s, j, b) {
			s = ""
			for (j = 0; j < lim && (o + j) < n; j++) {
				b = B[o + j]
				if (b == 0) break
				s = s sprintf("%c", b)
			}
			return s
		}
		END {
			if (n < 64 || B[0] != 127 || B[1] != 69 || B[2] != 76 || B[3] != 70 || B[4] != 2 || B[5] != 1) exit 1
			shoff = u64(40); shent = u16(58); shnum = u16(60); shstr = u16(62)
			if (shoff <= 0 || shent < 64 || shstr >= shnum) exit 1
			s0 = shoff + shstr * shent
			if (s0 + 40 > n) exit 1
			stroff = u64(s0 + 24); strsz = u64(s0 + 32)
			for (i = 0; i < shnum; i++) {
				sc = shoff + i * shent
				if (sc + 40 > n) break
				nm = cstr(stroff + u32(sc), 64)
				if (nm == "__versions") {
					voff = u64(sc + 24); vsz = u64(sc + 32)
					for (p = voff; p + 64 <= voff + vsz && p + 64 <= n; p += 64) {
						sym = cstr(p + 8, 56)
						if (sym == "get_next_memcg" || sym == "get_next_memcg_break" ||
						    sym == "get_mem_cgroup_app_name" || sym == "get_mem_cgroup_app_uid" ||
						    sym == "free_zram_is_ok") {
							printf "%s 0x%02x%02x%02x%02x\n", sym, B[p + 3], B[p + 2], B[p + 1], B[p]
						}
					}
					exit 0
				}
			}
			exit 2
		}
	'
}

# Fail-Closed KO variant router (matches ace5pro-menghua-tool zram_lz4kds.rs):
#   1. Probe oplus_exit_mm_optimize.ko & oplus_bsp_fg_protect.ko mem_cgroup __versions CRCs;
#      any unknown CRC or C17/C16 contradiction -> mismatch.
#   2. If neither exists (ColorOS 15 slim topology), verify oplus_bsp_zram_opt.ko free_zram_is_ok == 0x6707077b -> c16.
#   3. Otherwise -> mismatch (Fail-Closed).
lz_select_ko_variant() {
	_probe_present=0
	_got=""
	_saw_next=0
	_mismatch=0

	for _dm in oplus_exit_mm_optimize oplus_bsp_fg_protect; do
		_ko="$LZ4KDS_VENDOR_MODULES_DIR/${_dm}.ko"
		[ -f "$_ko" ] || continue
		_probe_present=1
		_lines=$(lz_probe_versions_ko "$_ko" 2>/dev/null) || {
			_mismatch=1
			break
		}
		_old_ifs="$IFS"
		IFS='
'
		for _ln in $_lines; do
			_sym=${_ln%% *}
			_crc=${_ln#* }
			_v=""
			case "$_sym" in
			get_next_memcg)
				_saw_next=1
				case "$_crc" in
				0x5479186f) _v="c17" ;;
				0xcd830fec) _v="c16" ;;
				*) _mismatch=1 ;;
				esac
				;;
			get_next_memcg_break)
				case "$_crc" in
				0x3456ab52) _v="c17" ;;
				0x044200e2) _v="c16" ;;
				*) _mismatch=1 ;;
				esac
				;;
			get_mem_cgroup_app_name)
				case "$_crc" in
				0x624f07cb) _v="c17" ;;
				0x1d4a9ccd) _v="c16" ;;
				*) _mismatch=1 ;;
				esac
				;;
			get_mem_cgroup_app_uid)
				case "$_crc" in
				0xd4be919d) _v="c17" ;;
				0xf866e752) _v="c16" ;;
				*) _mismatch=1 ;;
				esac
				;;
			esac
			if [ "$_mismatch" = "1" ]; then
				break
			fi
			if [ -n "$_v" ]; then
				if [ -z "$_got" ]; then
					_got="$_v"
				elif [ "$_got" != "$_v" ]; then
					_mismatch=1
					break
				fi
			fi
		done
		IFS="$_old_ifs"
		[ "$_mismatch" = "1" ] && break
	done

	if [ "$_mismatch" = "1" ]; then
		echo "mismatch"
		return 1
	fi

	if [ "$_saw_next" = "1" ] && [ -n "$_got" ]; then
		echo "$_got"
		return 0
	fi

	if [ "$_probe_present" = "0" ]; then
		_zopt="$LZ4KDS_VENDOR_MODULES_DIR/oplus_bsp_zram_opt.ko"
		if [ -f "$_zopt" ]; then
			_zlines=$(lz_probe_versions_ko "$_zopt" 2>/dev/null) || {
				echo "mismatch"
				return 1
			}
			_old_ifs="$IFS"
			IFS='
'
			for _ln in $_zlines; do
				_sym=${_ln%% *}
				_crc=${_ln#* }
				if [ "$_sym" = "free_zram_is_ok" ]; then
					IFS="$_old_ifs"
					if [ "$_crc" = "0x6707077b" ]; then
						echo "c16"
						return 0
					fi
					echo "mismatch"
					return 1
				fi
			done
			IFS="$_old_ifs"
		fi
	fi

	echo "mismatch"
	return 1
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
ui_print " 模块 ID: $MODID | ColorOS 15/16/17 全系适配"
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

if lz_kmi_supported "$LZ4KDS_UNAME_R"; then
	ui_print "- 内核 KMI 校验通过: $LZ4KDS_UNAME_R"
else
	abort "! 内核 KMI 不匹配: $LZ4KDS_UNAME_R（仅适配 GKI 6.6.<n>-android15-8-* 4K 官方内核）"
fi

if [ ! -f "$LZ4KDS_VENDOR_ZSMALLOC" ]; then
	abort "! 未找到原厂驱动: $LZ4KDS_VENDOR_ZSMALLOC（无法安全复用原厂 zsmalloc）"
fi

# 2. Select matching KO variant by stock downstream export CRCs (Fail-Closed)
SELECTED_VARIANT=$(lz_select_ko_variant) || true
case "$SELECTED_VARIANT" in
	c17)
		SELECTED_KO_SRC="$KO_C17_SRC"
		ui_print "- 下游符号 CRC 自检通过：自动匹配 C17 变体（ColorOS 17 / 6.6.118+ 基线）"
		;;
	c16)
		SELECTED_KO_SRC="$KO_C16_SRC"
		ui_print "- 下游符号 CRC 自检通过：自动匹配 C16 变体（ColorOS 15/16 基线，通吃 6.6.89 / 6.6.118）"
		;;
	*)
		abort "! 本机原厂下游模块导出符号 CRC 与内置 C17/C16 基线均不匹配，已 Fail-Closed 拒绝安装"
		;;
esac

if [ ! -f "$SELECTED_KO_SRC" ]; then
	abort "! 安装包不完整：缺少 ${SELECTED_KO_SRC#$MODPATH/}"
fi

mkdir -p "$MODPATH/preinit" || abort "! 创建 preinit 目录失败"
cp -f "$SELECTED_KO_SRC" "$KO_FILE" || abort "! 拷贝选中变体 KO 到 preinit 失败"
printf '%s\n' "$SELECTED_VARIANT" >"$VARIANT_FILE" || abort "! 写入变体记录失败"
rm -rf "$MODPATH/lib"

# 3. Device / metadata / bootcount advisories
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

# 4. Conflict & coexistence checks (non-destructive warnings)
for other in lz4kds lz4kds_sidecar op13_zram_extend; do
	if [ -d "$LZ4KDS_MODULES_DIR/$other" ] && \
	   [ ! -f "$LZ4KDS_MODULES_DIR/$other/disable" ] && \
	   [ ! -f "$LZ4KDS_MODULES_DIR/$other/remove" ]; then
		ui_print "! 检测到互斥的 ZRAM 侧载模块 [$other] 处于启用状态！"
		ui_print "  请先在管理器中禁用或卸载 [$other] 再重启，避免双模块竞争 preinit"
	fi
done

for _mht in menghua_tempo menghua_ace5pro; do
	if [ -d "$LZ4KDS_MODULES_DIR/$_mht" ] && \
	   [ ! -f "$LZ4KDS_MODULES_DIR/$_mht/disable" ] && \
	   [ ! -f "$LZ4KDS_MODULES_DIR/$_mht/remove" ]; then
		ui_print "- 检测到梦华萤律 [$_mht]：主模块 V3.1.0+ 会自动让渡 ZRAM（不双加载）"
	fi
done

# 5. Preserve user preinit config on upgrade, or apply 1:1 RAM-aligned default size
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

# 6. Permissions (runner.c requires root:root & non-group/other-writable for preinit files)
set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/preinit" 0 0 0755
set_perm "$CONF_FILE" 0 0 0644
set_perm "$KO_FILE" 0 0 0644
set_perm "$VARIANT_FILE" 0 0 0644
set_perm "$MODPATH/service.sh" 0 0 0755
set_perm "$MODPATH/uninstall.sh" 0 0 0755
set_perm "$MODPATH/zramctl.sh" 0 0 0755

ui_print "- 已部署变体 [$SELECTED_VARIANT]，ksud 将在安装收尾自动同步 preinit 到 /metadata"
ui_print "- 状态与调参: sh /data/adb/modules/$MODID/zramctl.sh status"
ui_print "- 卸载或禁用模块后重启即 100% 还原原厂 ZRAM"
