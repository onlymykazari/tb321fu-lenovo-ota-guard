#!/system/bin/sh
# KernelSU/SukiSU late_start service: non-blocking, run once per boot.

MODDIR=${0%/*}
. "$MODDIR/guard-lib.sh"

# Package Manager is only used after Android has finished booting. This script
# is non-blocking and never writes during early boot or post-fs-data.
while [ "$(getprop sys.boot_completed)" != "1" ]; do
  sleep 5
done

sleep 5

if [ -f "$PAUSED_FLAG" ]; then
  log_msg "boot: guard is paused; no package change"
  exit 0
fi

enforce_guard >/dev/null 2>&1
exit $?
