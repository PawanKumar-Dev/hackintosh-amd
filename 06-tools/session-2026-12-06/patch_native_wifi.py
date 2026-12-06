import plistlib, os, shutil

GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
WORK = r"C:\Projects\hackintosh-amd\_work\live"
os.makedirs(WORK, exist_ok=True)

NEW_ENTRY = {
    "Arch": "x86_64",
    "BundlePath": "RTL8188EAirport.kext",
    "Comment": "Native RTL8188EU Wi-Fi (IO80211/Airport) - replaces RtWlanU",
    "Enabled": True,
    "ExecutablePath": "Contents/MacOS/RTL8188EAirport",
    "MaxKernel": "",
    "MinKernel": "22.0.0",
    "PlistPath": "Contents/Info.plist",
}

for tag in ("BOOT", "OC"):
    p = os.path.join(WORK, "%s-config.plist" % tag)
    d = plistlib.load(open(p, "rb"))
    print("=" * 72)
    print("%s  (%d bytes)" % (tag, os.path.getsize(p)))

    add = d["Kernel"]["Add"]
    before = [a.get("BundlePath") for a in add]
    print("  Kernel:Add before (%d):" % len(add))
    for a in add:
        print("     %-32s enabled=%s" % (a.get("BundlePath"), a.get("Enabled")))

    # 1. drop the vendor Realtek kexts (they conflict with the native driver)
    keep = [a for a in add if a.get("BundlePath") not in ("RtWlanU.kext", "RtWlanU1827.kext")]
    removed = [a.get("BundlePath") for a in add if a.get("BundlePath") in ("RtWlanU.kext", "RtWlanU1827.kext")]
    d["Kernel"]["Add"] = keep

    # 2. add the native Airport kext
    if not any(a.get("BundlePath") == "RTL8188EAirport.kext" for a in keep):
        keep.append(dict(NEW_ENTRY))
    d["Kernel"]["Add"] = keep

    print("  removed: %s" % removed)
    print("  Kernel:Add after (%d):" % len(keep))
    for a in keep:
        print("     %-32s enabled=%s" % (a.get("BundlePath"), a.get("Enabled")))

    # 3. everything else must be untouched - show the critical values
    print("  boot-args      : %s" % d["NVRAM"]["Add"][GUID]["boot-args"])
    print("  csr            : 0x%04X" % int.from_bytes(d["NVRAM"]["Add"][GUID]["csr-active-config"], "little"))
    print("  NVRAM.Delete   : %s" % d["NVRAM"]["Delete"][GUID])
    print("  ScanPolicy     : %s" % d["Misc"]["Security"].get("ScanPolicy"))
    print("  HideAuxiliary  : %s" % d["Misc"]["Boot"].get("HideAuxiliary"))
    print("  Tools          : %s" % [t.get("Name") for t in d.get("Tools", [])])
    print("  block kext     : %s" % [(b.get("Identifier"), b.get("Strategy"), b.get("Enabled")) for b in d["Kernel"].get("Block", [])])
    print("  hpet enabled   : %s" % [a.get("Enabled") for a in d["ACPI"]["Add"] if a.get("Path") == "SSDT-HPET.aml"])
    print("  entry          : %s" % d["Misc"]["Boot"]["Entries"][0]["Name"])

    with open(p, "wb") as f:
        plistlib.dump(d, f, fmt=plistlib.FMT_XML, sort_keys=True)

    v = plistlib.load(open(p, "rb"))
    raw = open(p, "rb").read()
    paths = [a.get("BundlePath") for a in v["Kernel"]["Add"]]
    assert "RtWlanU.kext" not in paths and "RtWlanU1827.kext" not in paths, "vendor kext still present"
    assert "RTL8188EAirport.kext" in paths, "new kext missing"
    print("  -> wrote %d bytes, BOM=%s, CRLF=%s" % (len(raw), raw[:3] == b"\xef\xbb\xbf", b"\r\n" in raw))
print("PATCH-OK")
