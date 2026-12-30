#!/system/bin/sh
# Shared helpers for TB321FU Lenovo OTA Guard.
# Only one package is ever touched: com.lenovo.ota for Android user 0.

PACKAGE=com.lenovo.ota
USER_ID=0
STATE_DIR=/data/adb/tb321fu_ota_guard
PAUSED_FLAG="$STATE_DIR/paused"
OWNED_FLAG="$STATE_DIR/owned"
LOG_FILE="$STATE_DIR/guard.log"
PM=/system/bin/pm

ensure_state_dir() {
  mkdir -p "$STATE_DIR" 2>/dev/null || return 1
  chmod 0700 "$STATE_DIR" 2>/dev/null || true
}

log_msg() {
  ensure_state_dir || return 0
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG_FILE" 2>/dev/null || true
}

package_installed() {
  [ -n "$("$PM" path "$PACKAGE" 2>/dev/null)" ]
}

package_disabled() {
  "$PM" list packages -d --user "$USER_ID" 2>/dev/null | grep -qx "package:$PACKAGE"
}

# Re-freeze only when the caller decided that the guard is active.
# Ownership is recorded only when we observed an enabled package and then
# attempted to disable it, so a pre-existing disable is not undone by this module.
enforce_guard() {
  ensure_state_dir || {
    echo "OTA Guard: cannot create $STATE_DIR"
    return 1
  }

  if ! package_installed; then
    log_msg "skip: $PACKAGE is not installed on this device"
    echo "OTA Guard: $PACKAGE is not installed; nothing changed"
    return 2
  fi

  if package_disabled; then
    log_msg "already disabled: $PACKAGE for user $USER_ID"
    echo "OTA Guard: $PACKAGE is already disabled for user $USER_ID"
    return 0
  fi

  if [ ! -f "$OWNED_FLAG" ]; then
    if ! : > "$OWNED_FLAG"; then
      log_msg "error: cannot create ownership marker"
      echo "OTA Guard: cannot create ownership marker"
      return 1
    fi
  fi

  out="$("$PM" disable-user --user "$USER_ID" "$PACKAGE" 2>&1)"
  rc=$?
  sleep 1

  if package_disabled; then
    log_msg "disabled: $PACKAGE for user $USER_ID (rc=$rc)"
    echo "OTA Guard: disabled $PACKAGE for user $USER_ID"
    return 0
  fi

  # Keep the ownership marker: the module initiated the state change and must
  # be able to undo it even if Package Manager reporting was delayed.
  log_msg "error: disable not confirmed (rc=$rc): $out"
  echo "OTA Guard: disable not confirmed (rc=$rc): $out"
  return 1
}

# Re-enable only what this module owned. Returns:
#   0 restored or nothing was owned
#   1 Package Manager could not re-enable the package
#   3 package is disabled but was not disabled by this module
restore_owned() {
  if ! package_installed; then
    rm -f "$OWNED_FLAG"
    log_msg "restore: $PACKAGE is not installed; ownership marker cleared"
    return 0
  fi

  if [ ! -f "$OWNED_FLAG" ]; then
    if package_disabled; then
      log_msg "restore skipped: $PACKAGE was already disabled before this module"
      echo "OTA Guard: $PACKAGE is disabled, but not by this module; left unchanged"
      return 3
    fi
    log_msg "restore skipped: nothing owned by this module"
    return 0
  fi

  out="$("$PM" enable --user "$USER_ID" "$PACKAGE" 2>&1)"
  rc=$?
  sleep 1

  if [ "$rc" -eq 0 ] && ! package_disabled; then
    rm -f "$OWNED_FLAG"
    log_msg "restored: $PACKAGE enabled for user $USER_ID"
    echo "OTA Guard: re-enabled $PACKAGE for user $USER_ID"
    return 0
  fi

  log_msg "error: could not re-enable $PACKAGE (rc=$rc): $out"
  echo "OTA Guard: could not re-enable $PACKAGE (rc=$rc): $out"
  return 1
}
