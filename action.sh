#!/system/bin/sh
# SukiSU Nova Action button: toggle between protecting and pausing.

MODDIR=${0%/*}
. "$MODDIR/guard-lib.sh"

ensure_state_dir || {
  echo "OTA Guard: cannot create $STATE_DIR"
  exit 1
}

if [ -f "$PAUSED_FLAG" ]; then
  rm -f "$PAUSED_FLAG"
  echo "Lenovo OTA Guard: resuming protection"
  enforce_guard
  rc=$?
  if [ "$rc" -eq 0 ]; then
    echo "Protection is active. $PACKAGE is frozen for user 0; no reboot needed."
  else
    echo "Protection flag is on, but the freeze was not confirmed. See $LOG_FILE"
  fi
  exit "$rc"
fi

: > "$PAUSED_FLAG" || {
  echo "OTA Guard: cannot write $PAUSED_FLAG"
  exit 1
}
echo "Lenovo OTA Guard: pausing protection"
restore_owned
rc=$?
if [ "$rc" -eq 0 ]; then
  echo "Protection is paused. Reboot will not re-freeze $PACKAGE; tap Action again to resume."
elif [ "$rc" -eq 3 ]; then
  echo "Protection is paused. $PACKAGE was already disabled independently and was left unchanged."
  echo "Manual restore if desired: su -c 'pm enable --user 0 $PACKAGE'"
  exit 0
else
  echo "Protection is paused, but re-enabling $PACKAGE failed. See $LOG_FILE"
  echo "Manual restore: su -c 'pm enable --user 0 $PACKAGE'"
fi
exit "$rc"
