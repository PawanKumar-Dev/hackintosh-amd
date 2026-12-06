import plistlib, os, sys

GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
GPU_ARGS = ("-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4 "
            "-nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 "
            "nvrmsettle=10000")
DORM = "-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4"
EXPECTED_DELETE = ["boot-args", "ForceDisplayRotationInEFI", "csr-active-config", "nullmoth-remove"]
PATH = ("PciRoot(0x0)/Pci(0x1,0x3)/Pci(0x0,0x1)/Sata(0x1,0xFFFF,0x0)/"
        "HD(1,GPT,DF07E8EC-4435-43CC-B9BC-97D89DC45A54,0x28,0x64000)/"
        "VenMedia(BE74FCF7-0B7C-49F3-9147-01F4042E6842,A6D60DDC4C14554EA50BD8AC46B6DCF4)/"
        "\\F9BDB3AC-C66E-4A41-8464-405CFF023881\\System\\Library\\CoreServices\\boot.efi")

P = F = 0
def ck(label, expected, actual):
    global P, F
    if expected == actual:
        print("  PASS  %s" % label); P += 1
    else:
        print("  FAIL  %s\n         expected: %r\n         actual  : %r" % (label, expected, actual)); F += 1
def ckhas(label, needle, hay):
    global P, F
    if needle in hay:
        print("  PASS  %s" % label); P += 1
    else:
        print("  FAIL  %s (missing %r)" % (label, needle)); F += 1
def cknot(label, needle, hay):
    global P, F
    if needle not in hay:
        print("  PASS  %s" % label); P += 1
    else:
        print("  FAIL  %s (found %r)" % (label, needle)); F += 1

base = r"C:\Projects\hackintosh-amd\_work\rmfix"

print("### A. INTERNAL SSD configs (the ones that will boot) ###")
for tag in ("OC", "BOOT"):
    p = os.path.join(base, tag + ".plist")
    d = plistlib.load(open(p, "rb"))
    print("--- %s" % tag)
    add = d["NVRAM"]["Add"][GUID]
    ck("boot-args == upstream GPU recipe", GPU_ARGS, add.get("boot-args"))
    cknot("no nv_disable=1", "nv_disable=1", add.get("boot-args", ""))
    cknot("no -wegnoegpu", "-wegnoegpu", add.get("boot-args", ""))
    ck("csr-active-config == 0x0A43", 0x0A43,
       int.from_bytes(add.get("csr-active-config"), "little"))
    ck("NVRAM.Delete == expected list", EXPECTED_DELETE, list(d["NVRAM"]["Delete"].get(GUID, [])))
    ck("Misc.Boot.Args == boot-args", GPU_ARGS, d["Misc"]["Boot"].get("Args"))
    ck("Misc.Boot.PickerMode", "Builtin", d["Misc"]["Boot"].get("PickerMode"))
    ck("Misc.Boot.Timeout", 120, d["Misc"]["Boot"].get("Timeout"))
    ck("Misc.Boot.ShowPicker", True, d["Misc"]["Boot"].get("ShowPicker"))
    ents = d["Misc"]["Boot"].get("Entries", [])
    ck("one custom entry", 1, len(ents))
    if ents:
        ck("entry name", "macOS 15 (internal SSD)", ents[0].get("Name"))
        ck("entry path == OpenCore device-path text", PATH, ents[0].get("Path"))
        ckhas("entry uses backslashes", "\\CoreServices\\boot.efi", ents[0].get("Path", ""))
        cknot("entry has no forward-slash file part", "CoreServices/boot.efi", ents[0].get("Path", ""))
    blk = [b for b in d["Kernel"].get("Block", []) if b.get("Identifier") == "com.apple.iokit.IONDRVSupport"]
    ck("IONDRVSupport block present", 1, len(blk))
    if blk:
        ck("block Enabled", True, blk[0].get("Enabled"))
        ck("block Strategy", "Exclude", blk[0].get("Strategy"))
    hpet = [a for a in d["ACPI"].get("Add", []) if a.get("Path") == "SSDT-HPET.aml"]
    ck("SSDT-HPET entry present", 1, len(hpet))
    if hpet:
        ck("SSDT-HPET disabled", False, hpet[0].get("Enabled"))
    ck("Debug.Target", 67, d["Misc"]["Debug"].get("Target"))
    ck("ExposeSensitiveData", 7, d["Misc"]["Security"].get("ExposeSensitiveData"))
    ck("SecureBootModel", "Disabled", d["Misc"]["Security"].get("SecureBootModel"))
    ck("ProvideCurrentCpuInfo", True, d["Kernel"]["Quirks"].get("ProvideCurrentCpuInfo"))
    names = [t.get("Name") for t in d.get("Tools", [])]
    ck("tool 'Remove NVIDIA driver' present", True, "Remove NVIDIA driver" in names)
    ck("tool 'Start once without NVIDIA driver' present", True, "Start once without NVIDIA driver" in names)
    addl = [a.get("BundlePath") for a in d["Kernel"].get("Add", [])]
    for k in ("AMFIPass.kext", "Lilu.kext", "WhateverGreen.kext"):
        ck("%s in Kernel:Add" % k, True, k in addl)
    raw = open(p, "rb").read()
    ck("no BOM", False, raw[:3] == b"\xef\xbb\xbf")
    ck("LF only (no CR)", False, b"\r\n" in raw)

print()
print("### B. STICK configs must stay dormant (Rule 1) ###")
for tag, fn in (("OC", "OC-config.plist"), ("BOOT", "BOOT-config.plist")):
    p = os.path.join(r"C:\Projects\hackintosh-amd\_work\safe-baseline", fn)
    d = plistlib.load(open(p, "rb"))
    print("--- stick %s" % tag)
    add = d["NVRAM"]["Add"][GUID]
    ck("boot-args == dormant", DORM, add.get("boot-args"))
    for bad in ("nvfb=1", "nvaccel=1", "nvfbheads", "amfi_get_out_of_my_way", "amfi=0x80",
                "nvrmsettle", "ipc_control_port_options", "nv_disable"):
        cknot("no %s" % bad, bad, add.get("boot-args", ""))
    cknot("no nullmoth-remove in Delete (stick's tools must still work)",
          "nullmoth-remove", str(d["NVRAM"]["Delete"].get(GUID, [])))
    ck("no nullmoth-remove in Add", None, add.get("nullmoth-remove"))

print()
print("================================================")
print(" PASS: %d    FAIL: %d" % (P, F))
print("================================================")
sys.exit(1 if F else 0)
