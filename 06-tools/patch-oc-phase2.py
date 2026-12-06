#!/usr/bin/env python3
"""
Patch an OpenCore config.plist from Windows (no macOS required).

  phase 1 : boot-args moves from NVRAM/Add to NVRAM/Delete
            -> OpenCore erases the stale installer value at next boot
  phase 2 : boot-args goes back into NVRAM/Add with the correct value
            -> the kernel finally receives nvfb=1 / amfi=0x80 etc.

An optional extra string is appended to the kernel arguments, e.g. "-s"
to force macOS into Safe Mode without any keyboard trickery.

Usage:
  python patch-oc-phase2.py <config.plist> [phase] [extra-args]
"""
import plistlib
import shutil
import sys

GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
BASE = ("nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth "
        "amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 "
        "gfxrst=4 alcid=13")


def main() -> int:
    if len(sys.argv) < 2:
        print(__doc__)
        return 2

    path = sys.argv[1]
    phase = sys.argv[2] if len(sys.argv) > 2 else "2"
    extra = sys.argv[3] if len(sys.argv) > 3 else ""
    args = BASE + ((" " + extra.strip()) if extra.strip() else "")

    with open(path, "rb") as fh:
        cfg = plistlib.load(fh)

    shutil.copy(path, path + ".bak-phase%s" % phase)

    nvram = cfg.setdefault("NVRAM", {})
    add = nvram.setdefault("Add", {}).setdefault(GUID, {})
    delete = [x for x in nvram.setdefault("Delete", {}).get(GUID, [])
              if x != "boot-args"]

    if phase == "1":
        delete.append("boot-args")
        add.pop("boot-args", None)
    else:
        add["boot-args"] = args

    nvram.setdefault("Delete", {})[GUID] = delete

    boot = cfg.setdefault("Misc", {}).setdefault("Boot", {})
    boot["Args"] = args
    boot["Timeout"] = 30

    with open(path, "wb") as fh:
        plistlib.dump(cfg, fh, fmt=plistlib.FMT_XML)

    print("patched phase %s -> %s" % (phase, path))
    print("  Add boot-args    :", add.get("boot-args", "(absent)"))
    print("  Delete boot-args :", "boot-args" in delete)
    print("  Misc.Boot.Args   :", boot["Args"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
