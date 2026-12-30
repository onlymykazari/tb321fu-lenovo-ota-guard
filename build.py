#!/usr/bin/env python3
"""Build the deterministic install ZIP for TB321FU Lenovo OTA Guard."""

from __future__ import annotations

import hashlib
import zipfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DIST = ROOT / "dist"
OUT = DIST / "tb321fu_ota_guard-v1.0.zip"
FILES = {
    "module.prop": 0o644,
    "guard-lib.sh": 0o755,
    "service.sh": 0o755,
    "action.sh": 0o755,
    "uninstall.sh": 0o755,
}


def main() -> None:
    DIST.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(OUT, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for name, mode in FILES.items():
            data = (ROOT / name).read_bytes()
            if b"\r" in data:
                raise SystemExit(f"CR byte found in {name}; module files must use LF")
            if name.endswith(".sh") and not data.startswith(b"#!/system/bin/sh\n"):
                raise SystemExit(f"{name}: unexpected shebang")
            info = zipfile.ZipInfo(name, date_time=(2026, 1, 1, 0, 0, 0))
            info.create_system = 3
            info.external_attr = (0o100000 | mode) << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            zf.writestr(info, data)

    digest = hashlib.sha256(OUT.read_bytes()).hexdigest()
    (DIST / (OUT.name + ".sha256")).write_text(f"{digest}  {OUT.name}\n", encoding="ascii", newline="\n")
    print(f"{OUT.name} {OUT.stat().st_size} bytes")
    print(f"sha256 {digest}")


if __name__ == "__main__":
    main()
