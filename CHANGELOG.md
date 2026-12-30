# Changelog

## v1.0 — 2026-12-30

First public release. Target: TB321FU / ROW Android 17 / SukiSU Nova.

### Added

- KernelSU/SukiSU module `tb321fu_ota_guard`: after boot completes, freezes only `com.lenovo.ota` for user 0 with `pm disable-user`.
- On-device Action toggle: pause restores only a package the module disabled; resume re-freezes immediately.
- Ownership marker and persistent log under `/data/adb/tb321fu_ota_guard/`; a package already disabled before install is left alone.
- Best-effort `uninstall.sh` restore, plus clear manual recovery command in README.
- Deterministic `build.py` producing the install ZIP and matching `.sha256`.

### Verified on device

- Installed with `ksud module install`; device-side ZIP SHA-256 matched the local artifact.
- After a normal reboot: module `enabled=true, update=false, action=true, web=false`; `com.lenovo.ota` User 0 `enabled=3` (disabled-user), listed by `pm list packages -d --user 0`, no running process.
- Real `ksud module action tb321fu_ota_guard`: pause gave `enabled=1`; second Action gave `enabled=3` again. Final state: protection active.
- Release ZIP: `tb321fu_ota_guard-v1.0.zip`, 3066 bytes, SHA-256 `6ca0dccbd91e78be958a3dfe12fa8e9d79523ff8efc424ec34c73a84c73949c9`.

### Not verified on real device

- Persistence across a second reboot after the Action toggle test (the first reboot activated and froze successfully).
- Disabling the module in the manager, direct uninstall timing of `uninstall.sh`, or the exact UI of the OEM update page after freezing.
- Blocking any updater other than `com.lenovo.ota`.
