"""Cross-check the four live OpenCore configs in 09-final-configs/.

Usage:  python 06-tools/check-configs.py [path-to-09-final-configs]

Asserts the things that must differ between the two ESPs (the internal SSD
runs the GPU, the stick stays GPU-free) and the things that must not
(25 patches each, ScanPolicy 0, the custom picker entry, EFI/OC == EFI/BOOT
inside one ESP).
"""

import plistlib, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(HERE), "09-final-configs")
GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
LIVE_BOOTARGS = "-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 nvrmsettle=10000"

fails = []

def load(name):
    with open(os.path.join(REPO, name), "rb") as f:
        return plistlib.load(f)

def check(cond, msg):
    print(("PASS  " if cond else "FAIL  ") + msg)
    if not cond:
        fails.append(msg)

def csr_value(add):
    raw = add.get("csr-active-config", b"")
    if isinstance(raw, bytes) and len(raw) == 4:
        return int.from_bytes(raw, "little")
    return raw

for name in ["stick-OC.plist", "stick-BOOT.plist", "internal-OC.plist", "internal-BOOT.plist"]:
    p = load(name)
    nvr = p.get("NVRAM", {})
    add = nvr.get("Add", {}).get(GUID, {})
    dele = nvr.get("Delete", {}).get(GUID, [])
    args = add.get("boot-args", "")
    csr = csr_value(add)
    patches = p.get("Kernel", {}).get("Patch", [])
    ents = p.get("Misc", {}).get("Boot", {}).get("Entries", [])
    hide = p.get("Misc", {}).get("Boot", {}).get("HideAuxiliary")
    print(f"--- {name}")
    print(f"    boot-args      : {args}")
    print(f"    csr            : {csr}")
    print(f"    patches        : {len(patches)}")
    print(f"    NVRAM.Delete   : {dele}")
    print(f"    HideAuxiliary  : {hide}")
    print(f"    ScanPolicy     : {p.get('Misc',{}).get('Security',{}).get('ScanPolicy')}")
    print(f"    picker entries : {[e.get('Name') for e in ents]}")

    if name.startswith("internal"):
        check(args.strip() == LIVE_BOOTARGS, f"{name}: boot-args == the live kernel's kern.bootargs")
        check(csr == 0x0A43, f"{name}: csr-active-config = 0x0A43")
        check("nullmoth-remove" in dele, f"{name}: NVRAM.Delete contains nullmoth-remove")
        check(hide is True, f"{name}: HideAuxiliary = true (internal SSD hides the recovery entries)")
    else:
        check("nvfb=1" not in args and "nvaccel=1" not in args, f"{name}: stick stays GPU-free (Rule 1)")
        check("nv_disable=1" in args and "-nvoff" in args, f"{name}: stick keeps nv_disable=1 + -nvoff")
        check("nullmoth-remove" not in dele, f"{name}: stick's NVRAM.Delete does NOT contain nullmoth-remove")
        check(csr == 0x0A77, f"{name}: stick csr-active-config = 0x0A77")
        check(hide is False, f"{name}: stick keeps its full picker (HideAuxiliary = false)")
    check(len(patches) == 25, f"{name}: 25 patches")
    check(p.get("Misc", {}).get("Security", {}).get("ScanPolicy") == 0, f"{name}: ScanPolicy = 0")
    check(len(ents) >= 1, f"{name}: custom picker entry present")

for a, b in [("stick-OC.plist", "stick-BOOT.plist"), ("internal-OC.plist", "internal-BOOT.plist")]:
    pa, pb = load(a), load(b)
    check(pa.get("Kernel", {}).get("Patch") == pb.get("Kernel", {}).get("Patch"), f"{a} / {b}: same patch set")
    check(pa.get("NVRAM") == pb.get("NVRAM"), f"{a} / {b}: same NVRAM section")

print()
print("FAILURES:", len(fails))
for f in fails:
    print("  -", f)
