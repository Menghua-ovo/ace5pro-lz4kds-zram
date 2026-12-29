#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Lightweight CLI for ace5pro_lz4kds: inspect SDDC/mm_stat/downstream status & safely configure zram0.
#
# Usage:
#   sh zramctl.sh [status|show]
#   sh zramctl.sh algo <lz4kds|lz4kd|lz4|zstd|zstdn|zstdn_o|lzo|lzo-rle|lz4k|off> [--reboot]
#   sh zramctl.sh size <MB|NG|auto|0> [algo] [--reboot]
#   sh zramctl.sh auto [--reboot]        # 1:1 RAM-aligned size (12G->12288, 16G->16384) + lz4kds
#   sh zramctl.sh off [--reboot]         # restore vendor defaults (zram_size_mb=0, zram_algo=off)

MODID="ace5pro_lz4kds"
: "${LZ4KDS_MODDIR:=${0%/*}}"
[ -d "$LZ4KDS_MODDIR" ] || LZ4KDS_MODDIR="/data/adb/modules/$MODID"
: "${LZ4KDS_ROOT_PREFIX:=}"
: "${LZ4KDS_SYS_MOD:=${LZ4KDS_ROOT_PREFIX}/sys/module/oplus_bsp_hybridswap_zram}"
: "${LZ4KDS_ZRAM0:=${LZ4KDS_ROOT_PREFIX}/sys/block/zram0}"
: "${LZ4KDS_PROC_MODULES:=${LZ4KDS_ROOT_PREFIX}/proc/modules}"
: "${LZ4KDS_VENDOR_MODULES_DIR:=${LZ4KDS_ROOT_PREFIX}/vendor_dlkm/lib/modules}"
: "${LZ4KDS_PROC_SWAPS:=${LZ4KDS_ROOT_PREFIX}/proc/swaps}"
: "${LZ4KDS_MEMINFO:=${LZ4KDS_ROOT_PREFIX}/proc/meminfo}"
: "${LZ4KDS_KSUD:=${LZ4KDS_ROOT_PREFIX}/data/adb/ksu/bin/ksud}"
: "${LZ4KDS_DEV:=/dev/block/zram0}"

CONF="$LZ4KDS_MODDIR/preinit/preinit.conf"
STOCK_ZSMALLOC_REAL="/vendor_dlkm/lib/modules/oplus_bsp_zsmalloc.ko"
SWAP_PRIO=32758

find_meta_conf() {
	for base in \
		"${LZ4KDS_ROOT_PREFIX}/metadata/vold/ksu" \
		"${LZ4KDS_ROOT_PREFIX}/metadata/watchdog/ksu" \
		"${LZ4KDS_ROOT_PREFIX}/metadata/ksu"
	do
		if [ -d "$base/preinit" ]; then
			echo "$base/preinit/$MODID/preinit.conf"
			return 0
		fi
	done
	echo "${LZ4KDS_ROOT_PREFIX}/metadata/vold/ksu/preinit/$MODID/preinit.conf"
}

valid_algo() {
	case "$1" in
	lz4kds|lz4kd|lz4|zstd|lzo|lzo-rle|lz4hc|842|lz4k|zstdn|zstdn_o|off) return 0 ;;
	*) return 1 ;;
	esac
}

detect_auto_size_mb() {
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

read_current_conf() {
	CUR_CFG_SIZE=$(sed -n 's/.*zram_size_mb=\([0-9][0-9]*\).*/\1/p' "$CONF" 2>/dev/null | head -n 1)
	CUR_CFG_ALGO=$(sed -n 's/.*zram_algo=\([A-Za-z0-9_-][A-Za-z0-9_-]*\).*/\1/p' "$CONF" 2>/dev/null | head -n 1)
	[ -n "$CUR_CFG_SIZE" ] || CUR_CFG_SIZE=0
	[ -n "$CUR_CFG_ALGO" ] || CUR_CFG_ALGO=lz4kds
}

sync_meta() {
	META=$(find_meta_conf)
	if [ -r "$META" ] && cmp -s "$CONF" "$META" 2>/dev/null; then
		return 0
	fi
	if [ -x "$LZ4KDS_KSUD" ]; then
		"$LZ4KDS_KSUD" initrc refresh >/dev/null 2>&1 || true
		META=$(find_meta_conf)
		if [ -r "$META" ] && cmp -s "$CONF" "$META" 2>/dev/null; then
			return 0
		fi
	fi
	return 1
}

save_conf() {
	_sz="$1"
	_alg="$2"
	mkdir -p "${CONF%/*}" 2>/dev/null
	{
		echo "# SPDX-License-Identifier: GPL-2.0-only"
		echo "# Managed by ace5pro_lz4kds (reuse stock zsmalloc, Fail-Closed fallback to vendor.modprobe)"
		echo "insmod $STOCK_ZSMALLOC_REAL"
		if [ -n "$_sz" ] && [ "$_sz" != "0" ]; then
			echo "insmod oplus_bsp_hybridswap_zram.ko zram_size_mb=$_sz zram_algo=$_alg"
		else
			echo "insmod oplus_bsp_hybridswap_zram.ko zram_algo=$_alg"
		fi
	} >"$CONF.tmp" && mv "$CONF.tmp" "$CONF" || {
		echo "ERROR: failed to write $CONF" >&2
		return 1
	}
	chmod 644 "$CONF" 2>/dev/null || true
	if sync_meta; then
		echo "已保存并同步到 /metadata: zram_size_mb=$_sz zram_algo=$_alg"
	else
		echo "已保存配置 (zram_size_mb=$_sz zram_algo=$_alg)；未检测到 /metadata 同步副本，请确认已运行: ksud initrc refresh"
	fi
}

parse_size_mb() {
	case "$1" in
	auto)
		detect_auto_size_mb
		return 0
		;;
	0)
		echo 0
		return 0
		;;
	*[Gg])
		_n=${1%[Gg]}
		case "$_n" in
		""|*[!0-9]*) return 1 ;;
		esac
		echo $((_n * 1024))
		return 0
		;;
	*)
		case "$1" in
		""|*[!0-9]*) return 1 ;;
		esac
		echo "$1"
		return 0
		;;
	esac
}

clamp_size_mb() {
	_s="$1"
	if [ "$_s" = "0" ]; then
		echo 0
		return 0
	fi
	if [ "$_s" -lt 512 ] || [ "$_s" -gt 65536 ]; then
		echo "ERROR: 容量须为 0（原厂）、auto 或 512..65536 MiB（收到: $_s）" >&2
		return 1
	fi
	if [ -r "$LZ4KDS_MEMINFO" ]; then
		_max=$(awk '/^MemTotal:/ {printf "%d", ($2 * 2) / 1024}' "$LZ4KDS_MEMINFO" 2>/dev/null)
		case "$_max" in
		""|*[!0-9]*) ;;
		*)
			if [ "$_max" -ge 512 ] && [ "$_s" -gt "$_max" ]; then
				echo "WARN: 容量 ${_s} MiB 超过 2x 物理内存上限，已钳制为 ${_max} MiB" >&2
				_s="$_max"
			fi
			;;
		esac
	fi
	echo "$_s"
}

cmd_status() {
	read_current_conf
	META=$(find_meta_conf)
	META_SYNC="missing"
	if [ -r "$META" ]; then
		if cmp -s "$CONF" "$META" 2>/dev/null; then
			META_SYNC="synced"
		else
			META_SYNC="out_of_sync"
		fi
	fi

	KO_VAR="unknown"
	[ -r "$LZ4KDS_MODDIR/ko_variant" ] && KO_VAR=$(cat "$LZ4KDS_MODDIR/ko_variant" 2>/dev/null | tr -d '\r\n')
	echo "== ace5pro_lz4kds 状态 =="
	echo "config       : zram_size_mb=$CUR_CFG_SIZE zram_algo=$CUR_CFG_ALGO (variant=$KO_VAR, meta=$META_SYNC)"
	if [ -x "$LZ4KDS_KSUD" ]; then
		echo "preinit      : $("$LZ4KDS_KSUD" module preinit status 2>/dev/null | tr '\n' ' ')"
	fi

	P="$LZ4KDS_SYS_MOD/parameters"
	if [ -r "$P/selftest_codec" ]; then
		echo "driver       : LZ4KDS (codec=$(cat "$P/selftest_codec" 2>/dev/null), io=$(cat "$P/selftest_io" 2>/dev/null), nodegrade=$(cat "$P/lz4kds_nodegrade" 2>/dev/null))"
	else
		echo "driver       : STOCK_OR_INACTIVE (未检测到 selftest_codec 参数)"
	fi

	DS=$(cat "$LZ4KDS_ZRAM0/disksize" 2>/dev/null | tr -d '\r\n')
	if [ -n "$DS" ]; then
		DS_MB=$(awk -v d="$DS" 'BEGIN{printf "%d", d/1048576}')
		echo "disksize     : $DS bytes (${DS_MB} MiB)"
	else
		echo "disksize     : unavailable"
	fi
	echo "comp_algo    : $(cat "$LZ4KDS_ZRAM0/comp_algorithm" 2>/dev/null)"

	if [ -r "$LZ4KDS_ZRAM0/mm_stat" ]; then
		awk '{
			orig=$1; comp=$2; mem=$3;
			ratio=(comp>0)?(orig/comp):0;
			printf "mm_stat      : orig=%.1f MiB, comp=%.1f MiB, mem=%.1f MiB, ratio=%.2fx\n",
				orig/1048576, comp/1048576, mem/1048576, ratio
		}' "$LZ4KDS_ZRAM0/mm_stat" 2>/dev/null
	fi

	if [ -r "$LZ4KDS_ZRAM0/sddc_stat" ]; then
		echo "== sddc_stat =="
		grep -E "^(enabled|aliases|deltas|saved_bytes|decode_failures|conversion_failures):" \
			"$LZ4KDS_ZRAM0/sddc_stat" 2>/dev/null
	fi

	echo -n "downstream   :"
	HAS_VDIR=0
	[ -d "$LZ4KDS_VENDOR_MODULES_DIR" ] && HAS_VDIR=1
	for dm in oplus_bsp_zram_opt oplus_exit_mm_optimize oplus_bsp_fg_protect; do
		if [ "$HAS_VDIR" = "1" ] && [ ! -f "$LZ4KDS_VENDOR_MODULES_DIR/${dm}.ko" ]; then
			echo -n " ${dm}=absent"
		elif [ -r "$LZ4KDS_PROC_MODULES" ] && grep -q "^${dm} " "$LZ4KDS_PROC_MODULES" 2>/dev/null; then
			echo -n " ${dm}=ok"
		elif [ -e "$LZ4KDS_SYS_MOD/holders/$dm" ]; then
			echo -n " ${dm}=holder"
		else
			echo -n " ${dm}=missing"
		fi
	done
	echo ""
}

try_hot_apply() {
	_tgt_mb="$1"
	_tgt_algo="$2"

	if [ "$_tgt_mb" = "0" ] || [ "$_tgt_algo" = "off" ]; then
		echo "配置涉及恢复原厂默认，重启后生效。"
		return 0
	fi
	if [ ! -e "$LZ4KDS_ZRAM0/disksize" ] || [ ! -b "$LZ4KDS_DEV" ]; then
		echo "未找到可热切换的 zram0 块设备，重启后生效。"
		return 0
	fi

	CUR_BYTES=$(cat "$LZ4KDS_ZRAM0/disksize" 2>/dev/null | tr -d '\r\n')
	PRE_ALGO=$(sed -n 's/.*\[\([^]]*\)\].*/\1/p' "$LZ4KDS_ZRAM0/comp_algorithm" 2>/dev/null)
	TGT_BYTES=$(awk -v m="$_tgt_mb" 'BEGIN{printf "%.0f", m*1048576}')

	SWAP_USED=$(awk '$1 ~ /zram0/ {print $4}' "$LZ4KDS_PROC_SWAPS" 2>/dev/null | head -n 1)
	MEM_AVAIL=$(awk '/^MemAvailable:/ {print $2}' "$LZ4KDS_MEMINFO" 2>/dev/null | head -n 1)
	if [ -n "$SWAP_USED" ] && [ "$SWAP_USED" != "0" ] && [ -n "$MEM_AVAIL" ]; then
		CAN=$(awk -v u="$SWAP_USED" -v a="$MEM_AVAIL" 'BEGIN{print (a > u + 262144) ? 1 : 0}')
		if [ "$CAN" != "1" ]; then
			echo "可用内存不足以安全 swapoff（swap_used=$((SWAP_USED / 1024)) MiB, avail=$((MEM_AVAIL / 1024)) MiB），已保存配置，重启后生效。"
			return 0
		fi
	fi

	P="$LZ4KDS_SYS_MOD/parameters"
	echo "$_tgt_mb" >"$P/zram_size_mb" 2>/dev/null || true
	if ! swapoff "$LZ4KDS_DEV" 2>/dev/null; then
		echo "swapoff 失败；配置已保存，重启后生效。"
		return 0
	fi

	echo 1 >"$LZ4KDS_ZRAM0/reset" 2>/dev/null
	[ -w "$P/lz4kds_nodegrade" ] && echo 0 >"$P/lz4kds_nodegrade" 2>/dev/null
	ALGO_OK=1
	echo "$_tgt_algo" >"$LZ4KDS_ZRAM0/comp_algorithm" 2>/dev/null || ALGO_OK=0
	[ -w "$P/lz4kds_nodegrade" ] && echo 1 >"$P/lz4kds_nodegrade" 2>/dev/null

	if [ "$ALGO_OK" = "1" ] && \
	   echo "$TGT_BYTES" >"$LZ4KDS_ZRAM0/disksize" 2>/dev/null && \
	   mkswap "$LZ4KDS_DEV" >/dev/null 2>&1 && \
	   swapon -p "$SWAP_PRIO" "$LZ4KDS_DEV" 2>/dev/null; then
		NOW_ALGO=$(sed -n 's/.*\[\([^]]*\)\].*/\1/p' "$LZ4KDS_ZRAM0/comp_algorithm" 2>/dev/null)
		echo "热切换成功：${_tgt_mb} MiB, algo=${NOW_ALGO:-$_tgt_algo}"
		return 0
	fi

	echo "热切换失败，正在回滚原有 zram0 配置..." >&2
	echo 1 >"$LZ4KDS_ZRAM0/reset" 2>/dev/null || true
	if [ -n "$PRE_ALGO" ]; then
		[ -w "$P/lz4kds_nodegrade" ] && echo 0 >"$P/lz4kds_nodegrade" 2>/dev/null
		echo "$PRE_ALGO" >"$LZ4KDS_ZRAM0/comp_algorithm" 2>/dev/null || true
		[ -w "$P/lz4kds_nodegrade" ] && echo 1 >"$P/lz4kds_nodegrade" 2>/dev/null
	fi
	[ -n "$CUR_BYTES" ] && echo "$CUR_BYTES" >"$LZ4KDS_ZRAM0/disksize" 2>/dev/null || true
	mkswap "$LZ4KDS_DEV" >/dev/null 2>&1 || true
	swapon -p "$SWAP_PRIO" "$LZ4KDS_DEV" 2>/dev/null || true
	echo "已回滚；新配置已写入 preinit.conf，重启后生效。" >&2
	return 1
}

usage() {
	cat <<'EOF'
用法:
  sh zramctl.sh [status|show]
  sh zramctl.sh algo <算法> [--reboot]
  sh zramctl.sh size <MiB|NG|auto|0> [算法] [--reboot]
  sh zramctl.sh auto [--reboot]
  sh zramctl.sh off [--reboot]
支持算法: lz4kds lz4kd lz4 zstd zstdn zstdn_o lzo lzo-rle lz4hc 842 lz4k off
EOF
}

REBOOT_ONLY=0
for arg in "$@"; do
	[ "$arg" = "--reboot" ] && REBOOT_ONLY=1
done

read_current_conf

case "${1:-status}" in
	status|show)
		cmd_status
		exit 0
		;;
	-h|--help|help)
		usage
		exit 0
		;;
	off)
		save_conf 0 off || exit 1
		echo "已切换为原厂默认，重启后生效。"
		exit 0
		;;
	auto)
		NEW_SZ=$(detect_auto_size_mb)
		NEW_ALG="lz4kds"
		save_conf "$NEW_SZ" "$NEW_ALG" || exit 1
		if [ "$REBOOT_ONLY" = "1" ]; then
			echo "已写入 1:1 运存对齐配置 (${NEW_SZ} MiB + ${NEW_ALG})，重启后生效。"
			exit 0
		fi
		try_hot_apply "$NEW_SZ" "$NEW_ALG"
		exit $?
		;;
	algo)
		[ -n "${2:-}" ] || { usage >&2; exit 1; }
		valid_algo "$2" || { echo "ERROR: 不支持的算法: $2" >&2; exit 1; }
		NEW_ALG="$2"
		NEW_SZ="$CUR_CFG_SIZE"
		save_conf "$NEW_SZ" "$NEW_ALG" || exit 1
		if [ "$REBOOT_ONLY" = "1" ]; then
			exit 0
		fi
		HOT_MB="$NEW_SZ"
		if [ "$HOT_MB" = "0" ] && [ -r "$LZ4KDS_ZRAM0/disksize" ]; then
			HOT_MB=$(awk -v d="$(cat "$LZ4KDS_ZRAM0/disksize" 2>/dev/null)" 'BEGIN{printf "%d", d/1048576}')
		fi
		try_hot_apply "$HOT_MB" "$NEW_ALG"
		exit $?
		;;
	size)
		[ -n "${2:-}" ] || { usage >&2; exit 1; }
		PARSED=$(parse_size_mb "$2") || { echo "ERROR: 容量格式错误: $2（示例: 12288、16G、auto、0）" >&2; exit 1; }
		NEW_SZ=$(clamp_size_mb "$PARSED") || exit 1
		NEW_ALG="$CUR_CFG_ALGO"
		if [ -n "${3:-}" ] && [ "$3" != "--reboot" ]; then
			valid_algo "$3" || { echo "ERROR: 不支持的算法: $3" >&2; exit 1; }
			NEW_ALG="$3"
		fi
		save_conf "$NEW_SZ" "$NEW_ALG" || exit 1
		if [ "$REBOOT_ONLY" = "1" ]; then
			exit 0
		fi
		try_hot_apply "$NEW_SZ" "$NEW_ALG"
		exit $?
		;;
	*)
		echo "ERROR: 未知子命令: $1" >&2
		usage >&2
		exit 1
		;;
esac
