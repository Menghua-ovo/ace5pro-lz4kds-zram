#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Post-boot verification and observability logger for ace5pro_lz4kds.

MODID="ace5pro_lz4kds"
: "${LZ4KDS_MODDIR:=${0%/*}}"
[ -d "$LZ4KDS_MODDIR" ] || LZ4KDS_MODDIR="/data/adb/modules/$MODID"
: "${LZ4KDS_ROOT_PREFIX:=}"
: "${LZ4KDS_SYS_MOD:=${LZ4KDS_ROOT_PREFIX}/sys/module/oplus_bsp_hybridswap_zram}"
: "${LZ4KDS_ZRAM0:=${LZ4KDS_ROOT_PREFIX}/sys/block/zram0}"
: "${LZ4KDS_PROC_MODULES:=${LZ4KDS_ROOT_PREFIX}/proc/modules}"
: "${LZ4KDS_VENDOR_MODULES_DIR:=${LZ4KDS_ROOT_PREFIX}/vendor_dlkm/lib/modules}"
: "${LZ4KDS_BOOT_ID_FILE:=${LZ4KDS_ROOT_PREFIX}/proc/sys/kernel/random/boot_id}"
: "${LZ4KDS_UPTIME_FILE:=${LZ4KDS_ROOT_PREFIX}/proc/uptime}"
: "${LZ4KDS_KSUD:=${LZ4KDS_ROOT_PREFIX}/data/adb/ksu/bin/ksud}"
: "${LZ4KDS_BOOT_WAIT_LOOPS:=45}"
: "${LZ4KDS_BOOT_WAIT_STEP:=2}"
: "${LZ4KDS_ZRAM_WAIT_LOOPS:=15}"
: "${LZ4KDS_ZRAM_WAIT_STEP:=1}"

LOG_DIR="$LZ4KDS_MODDIR/logs"
BOOT_LOG="$LOG_DIR/boot.log"
STATUS_ENV="$LOG_DIR/last_status.env"
BOOT_ID_MARK="$LOG_DIR/last_boot_id"

mkdir -p "$LOG_DIR" 2>/dev/null

# Wait for sys.boot_completed=1 (non-blocking late_start service)
i=0
while [ "$i" -lt "$LZ4KDS_BOOT_WAIT_LOOPS" ]; do
	if [ "${LZ4KDS_SKIP_BOOT_WAIT:-0}" = "1" ]; then
		break
	fi
	if [ "$(getprop sys.boot_completed 2>/dev/null)" = "1" ]; then
		break
	fi
	sleep "$LZ4KDS_BOOT_WAIT_STEP"
	i=$((i + 1))
done

# Wait briefly for init.oplus.nandswap.sh to initialize zram0 disksize & trigger IO self-test
j=0
while [ "$j" -lt "$LZ4KDS_ZRAM_WAIT_LOOPS" ]; do
	if [ "${LZ4KDS_SKIP_ZRAM_WAIT:-0}" = "1" ]; then
		break
	fi
	_ds=$(cat "$LZ4KDS_ZRAM0/disksize" 2>/dev/null | tr -d '\r\n')
	if [ -n "$_ds" ] && [ "$_ds" != "0" ]; then
		break
	fi
	sleep "$LZ4KDS_ZRAM_WAIT_STEP"
	j=$((j + 1))
done

# Deduplicate per boot via kernel boot_id
CUR_BOOT_ID=$(cat "$LZ4KDS_BOOT_ID_FILE" 2>/dev/null | tr -d '\r\n')
if [ -n "$CUR_BOOT_ID" ] && [ -r "$BOOT_ID_MARK" ]; then
	PREV_BOOT_ID=$(cat "$BOOT_ID_MARK" 2>/dev/null | tr -d '\r\n')
	if [ "$CUR_BOOT_ID" = "$PREV_BOOT_ID" ]; then
		exit 0
	fi
fi

PARAM_DIR="$LZ4KDS_SYS_MOD/parameters"
CODEC_ST=""
IO_ST=""
NODEGRADE=""
ZRAM_ALGO_PARM=""
ZRAM_SIZE_PARM=""
if [ -r "$PARAM_DIR/selftest_codec" ]; then
	CODEC_ST=$(cat "$PARAM_DIR/selftest_codec" 2>/dev/null | tr -d '\r\n')
fi
if [ -r "$PARAM_DIR/selftest_io" ]; then
	IO_ST=$(cat "$PARAM_DIR/selftest_io" 2>/dev/null | tr -d '\r\n')
fi
if [ -r "$PARAM_DIR/lz4kds_nodegrade" ]; then
	NODEGRADE=$(cat "$PARAM_DIR/lz4kds_nodegrade" 2>/dev/null | tr -d '\r\n')
fi
if [ -r "$PARAM_DIR/zram_algo" ]; then
	ZRAM_ALGO_PARM=$(cat "$PARAM_DIR/zram_algo" 2>/dev/null | tr -d '\r\n')
fi
if [ -r "$PARAM_DIR/zram_size_mb" ]; then
	ZRAM_SIZE_PARM=$(cat "$PARAM_DIR/zram_size_mb" 2>/dev/null | tr -d '\r\n')
fi

DISKSIZE=$(cat "$LZ4KDS_ZRAM0/disksize" 2>/dev/null | tr -d '\r\n')
DISKSIZE_MB="0"
if [ -n "$DISKSIZE" ]; then
	DISKSIZE_MB=$(awk -v d="$DISKSIZE" 'BEGIN{printf "%d", d/1048576}' 2>/dev/null || echo 0)
fi
COMP_RAW=$(cat "$LZ4KDS_ZRAM0/comp_algorithm" 2>/dev/null | tr -d '\r\n')
ACTIVE_ALGO=$(printf '%s\n' "$COMP_RAW" | sed -n 's/.*\[\([^]]*\)\].*/\1/p')
MM_STAT=$(cat "$LZ4KDS_ZRAM0/mm_stat" 2>/dev/null | tr -d '\r\n')
SDDC_PRESENT=0
[ -r "$LZ4KDS_ZRAM0/sddc_stat" ] && SDDC_PRESENT=1

# Verify stock downstream consumers present on this ROM (C15 may omit exit_mm / fg_protect)
DOWNSTREAM_OK=1
DOWNSTREAM_MISSING=""
DOWNSTREAM_LIST=""
HAS_VENDOR_DIR=0
[ -d "$LZ4KDS_VENDOR_MODULES_DIR" ] && HAS_VENDOR_DIR=1
for dm in oplus_bsp_zram_opt oplus_exit_mm_optimize oplus_bsp_fg_protect; do
	if [ "$HAS_VENDOR_DIR" = "1" ] && [ ! -f "$LZ4KDS_VENDOR_MODULES_DIR/${dm}.ko" ]; then
		DOWNSTREAM_LIST="${DOWNSTREAM_LIST}${DOWNSTREAM_LIST:+ }${dm}=absent"
		continue
	fi
	if [ -r "$LZ4KDS_PROC_MODULES" ] && grep -q "^${dm} " "$LZ4KDS_PROC_MODULES" 2>/dev/null; then
		DOWNSTREAM_LIST="${DOWNSTREAM_LIST}${DOWNSTREAM_LIST:+ }${dm}=ok"
	elif [ -e "$LZ4KDS_SYS_MOD/holders/$dm" ]; then
		DOWNSTREAM_LIST="${DOWNSTREAM_LIST}${DOWNSTREAM_LIST:+ }${dm}=holder"
	else
		DOWNSTREAM_OK=0
		DOWNSTREAM_MISSING="${DOWNSTREAM_MISSING}${DOWNSTREAM_MISSING:+ }${dm}"
		DOWNSTREAM_LIST="${DOWNSTREAM_LIST}${DOWNSTREAM_LIST:+ }${dm}=missing"
	fi
done

KO_VARIANT="unknown"
[ -r "$LZ4KDS_MODDIR/ko_variant" ] && KO_VARIANT=$(cat "$LZ4KDS_MODDIR/ko_variant" 2>/dev/null | tr -d '\r\n')

# Classify boot takeover state
STATE="UNKNOWN"
if [ -z "$CODEC_ST" ] && [ "$SDDC_PRESENT" = "0" ]; then
	STATE="FALLBACK_STOCK"
elif [ "$CODEC_ST" = "0" ] && [ "$SDDC_PRESENT" = "1" ]; then
	if [ "$DOWNSTREAM_OK" = "1" ] && { [ "$IO_ST" = "0" ] || [ "$IO_ST" = "-1" ]; }; then
		STATE="ACTIVE"
	else
		STATE="DEGRADED"
	fi
else
	STATE="DEGRADED"
fi

PREINIT_LINE=""
if [ -x "$LZ4KDS_KSUD" ]; then
	PREINIT_LINE=$("$LZ4KDS_KSUD" module preinit status 2>/dev/null | tr '\n' ';' | sed 's/;*$//')
fi

UPTIME=$(cut -d' ' -f1 "$LZ4KDS_UPTIME_FILE" 2>/dev/null | tr -d '\r\n')
BUILD_INC=$(getprop ro.build.version.incremental 2>/dev/null | tr -d '\r\n')
KERNEL_REL=$(uname -r 2>/dev/null | tr -d '\r\n')

{
	echo "=== boot_id=${CUR_BOOT_ID:-unknown} uptime=${UPTIME:-?} state=$STATE variant=$KO_VARIANT build=${BUILD_INC:-?} kernel=${KERNEL_REL:-?}"
	echo "selftest: codec=${CODEC_ST:-none} io=${IO_ST:-none} nodegrade=${NODEGRADE:-none} param_algo=${ZRAM_ALGO_PARM:-none} param_size_mb=${ZRAM_SIZE_PARM:-none}"
	echo "zram0: disksize=${DISKSIZE:-0} (${DISKSIZE_MB} MiB) active_algo=${ACTIVE_ALGO:-none} comp=${COMP_RAW:-none}"
	echo "downstream: ok=$DOWNSTREAM_OK ($DOWNSTREAM_LIST)"
	[ -n "$MM_STAT" ] && echo "mm_stat: $MM_STAT"
	[ -n "$PREINIT_LINE" ] && echo "preinit: $PREINIT_LINE"
	if [ "$SDDC_PRESENT" = "1" ]; then
		grep -E "^(enabled|aliases|deltas|saved_bytes|decode_failures|conversion_failures):" \
			"$LZ4KDS_ZRAM0/sddc_stat" 2>/dev/null
	fi
} >>"$BOOT_LOG" 2>/dev/null

# Rotate log to last 240 lines
tail -n 240 "$BOOT_LOG" >"$BOOT_LOG.tmp" 2>/dev/null && mv "$BOOT_LOG.tmp" "$BOOT_LOG"

# Machine-readable snapshot for zramctl.sh and external tools (read-only contract)
{
	echo "STATE=$STATE"
	echo "KO_VARIANT=$KO_VARIANT"
	echo "BOOT_ID=${CUR_BOOT_ID:-}"
	echo "SELFTEST_CODEC=${CODEC_ST:-}"
	echo "SELFTEST_IO=${IO_ST:-}"
	echo "SDDC_PRESENT=$SDDC_PRESENT"
	echo "DISKSIZE_MB=$DISKSIZE_MB"
	echo "ACTIVE_ALGO=${ACTIVE_ALGO:-}"
	echo "DOWNSTREAM_OK=$DOWNSTREAM_OK"
	echo "DOWNSTREAM_MISSING=$DOWNSTREAM_MISSING"
} >"$STATUS_ENV.tmp" 2>/dev/null && mv "$STATUS_ENV.tmp" "$STATUS_ENV"

if [ -n "$CUR_BOOT_ID" ]; then
	printf '%s\n' "$CUR_BOOT_ID" >"$BOOT_ID_MARK" 2>/dev/null
fi
exit 0
