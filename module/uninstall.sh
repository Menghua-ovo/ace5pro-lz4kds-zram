#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0-only
# Clean up all KernelSU preinit copies so uninstalling restores 100% stock ZRAM on next boot.

MODID="ace5pro_lz4kds"
: "${LZ4KDS_ROOT_PREFIX:=}"
: "${LZ4KDS_KSUD:=${LZ4KDS_ROOT_PREFIX}/data/adb/ksu/bin/ksud}"

for base in \
	"${LZ4KDS_ROOT_PREFIX}/metadata/vold/ksu" \
	"${LZ4KDS_ROOT_PREFIX}/metadata/watchdog/ksu" \
	"${LZ4KDS_ROOT_PREFIX}/metadata/ksu"
do
	rm -rf "$base/preinit/$MODID" 2>/dev/null
done

if [ -x "$LZ4KDS_KSUD" ]; then
	"$LZ4KDS_KSUD" initrc refresh >/dev/null 2>&1 || true
fi
exit 0
