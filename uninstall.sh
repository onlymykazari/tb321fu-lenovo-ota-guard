#!/system/bin/sh
# Best-effort restore when KernelSU/SukiSU removes the module.
# If this runs before Package Manager is usable, restore manually (see README).

MODDIR=${0%/*}
. "$MODDIR/guard-lib.sh"

# A fresh installation must not inherit an old pause toggle.
rm -f "$PAUSED_FLAG"

if [ -f "$OWNED_FLAG" ]; then
  if [ "$(getprop sys.boot_completed)" = "1" ]; then
    restore_owned >> /dev/null 2>&1
  else
    log_msg "uninstall: boot not complete; automatic restore skipped. Run: pm enable --user 0 $PACKAGE"
  fi
fi
exit 0
