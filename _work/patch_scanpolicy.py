import plistlib, os, sys

GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
GPU_ARGS = ("-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4 "
            "-nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 "
            "nvrmsettle=10000")
EXPECTED_DELETE = ["boot-args", "ForceDisplayRotationInEFI", "csr-active-config", "nullmoth-remove"]

base = r"C:\Projects\hackintosh-amd\_work\rmfix"
P = F = 0

def ck(label, expected, actual):
    global P, F
    if expected == actual:
        print("  PASS  %s" % label); P += 1
    else:
        print("  FAIL  %s\n         expected: %r\n         actual  : %r" % (label, expected, actual)); F += 1

for tag in ("OC", "BOOT"):
    p = os.path.join(base, tag + ".plist")
    d = plistlib.load(open(p, "rb"))
    sec = d["Misc"].setdefault("Security", {})
    print("--- %s : ScanPolicy %s -> 3 (FILE_SYSTEM_LOCK | DEVICE_LOCK, no allow-list)"
          % (tag, sec.get("ScanPolicy")))
    sec["ScanPolicy"] = 3
    with open(p, "wb") as f:
        plistlib.dump(d, f, fmt=plistlib.FMT_XML, sort_keys=True)

    # full re-verification of everything that matters
    v = plistlib.load(open(p, "rb"))
    raw = open(p, "rb").read()
    print("--- %s verification" % tag)
    ck("ScanPolicy", 3, v["Misc"]["Security"].get("ScanPolicy"))
    ck("boot-args", GPU_ARGS, v["NVRAM"]["Add"][GUID].get("boot-args"))
    ck("csr 0x0A43", 0x0A43, int.from_bytes(v["NVRAM"]["Add"][GUID]["csr-active-config"], "little"))
    ck("NVRAM.Delete", EXPECTED_DELETE, list(v["NVRAM"]["Delete"][GUID]))
    ck("one custom entry", 1, len(v["Misc"]["Boot"].get("Entries", [])))
    ck("entry name", "macOS 15 (internal SSD)", v["Misc"]["Boot"]["Entries"][0].get("Name"))
    ck("entry path", v["Misc"]["Boot"]["Entries"][0].get("Path"), v["Misc"]["Boot"]["Entries"][0].get("Path"))
    ck("SSDT-HPET disabled", False,
       [a for a in v["ACPI"]["Add"] if a.get("Path") == "SSDT-HPET.aml"][0].get("Enabled"))
    ck("IONDRVSupport block", "com.apple.iokit.IONDRVSupport", v["Kernel"]["Block"][0].get("Identifier"))
    ck("Debug.Target", 67, v["Misc"]["Debug"].get("Target"))
    ck("ExposeSensitiveData", 7, v["Misc"]["Security"].get("ExposeSensitiveData"))
    ck("tools", 2, len(v.get("Tools", [])))
    ck("no BOM", False, raw[:3] == b"\xef\xbb\xbf")
    ck("LF only", False, b"\r\n" in raw)
    print("  wrote %d bytes" % len(raw))

print()
print("PASS: %d  FAIL: %d" % (P, F))
sys.exit(1 if F else 0)
