import plistlib, shutil, os, datetime, sys

DORMANT = "-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4"

MACOS_PATH = (
    "PciRoot(0x0)/Pci(0x1,0x3)/Pci(0x0,0x1)/Sata(0x1,0xFFFF,0x0)/"
    "HD(2,GPT,89423B6B-C549-4958-A251-BF2FC1418D10,0x64028,0x1BEC0460)/"
    "VenMedia(BE74FCF7-0B7C-49F3-9147-01F4042E6842,A6D60DDC4C14554EA50BD8AC46B6DCF4)/"
    "F9BDB3AC-C66E-4A41-8464-405CFF023881/System/Library/CoreServices/boot.efi"
)

TARGETS = [
    r"D:\EFI\BOOT\config.plist",
    r"D:\EFI\OC\config.plist",
]

ts = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")

for path in TARGETS:
    print("=" * 70)
    print(path)
    with open(path, "rb") as f:
        d = plistlib.load(f)

    shutil.copy2(path, path + ".bak-dormant-" + ts)

    # 1) boot-args -> dormant (no nvfb / nvaccel / amfi / nvrmsettle)
    for guid, entries in d.get("NVRAM", {}).get("Add", {}).items():
        if guid.upper().startswith("7C436110"):
            old = entries.get("boot-args")
            entries["boot-args"] = DORMANT
            print("  NVRAM.Add boot-args")
            print("    old:", old)
            print("    new:", DORMANT)

    # 2) legacy Misc.Boot.Args (used by the 1401 app) -> same dormant string
    mb = d.setdefault("Misc", {}).setdefault("Boot", {})
    if "Args" in mb:
        old = mb["Args"]
        mb["Args"] = DORMANT
        print("  Misc.Boot.Args")
        print("    old:", old)
        print("    new:", DORMANT)

    # 3) disable the invalid (non-AML) SSDT-HPET.aml
    for a in d.get("ACPI", {}).get("Add", []):
        if a.get("Path", "").upper() == "SSDT-HPET.AML":
            a["Enabled"] = False
            print("  ACPI.Add SSDT-HPET.aml -> Enabled=False (source text, not compiled AML)")

    # 4) deterministic custom entry for macOS 15 on the internal SSD
    entries = mb.setdefault("Entries", [])
    if not any(e.get("Name") == "macOS 15 (internal SSD)" for e in entries):
        entries.append({
            "Arch": "x86_64",
            "Comment": "Static device path to the macOS 15 Preboot on the internal SSD",
            "Enabled": True,
            "Name": "macOS 15 (internal SSD)",
            "Path": MACOS_PATH,
        })
        print("  Misc.Boot.Entries: added 'macOS 15 (internal SSD)'")

    with open(path, "wb") as f:
        plistlib.dump(d, f, fmt=plistlib.FMT_XML, sort_keys=True)

    # verify
    with open(path, "rb") as f:
        v = plistlib.load(f)
    raw = open(path, "rb").read()
    print("  wrote %d bytes, BOM=%s" % (len(raw), raw[:3] == b"\xef\xbb\xbf"))
    print("  verify boot-args:", v["NVRAM"]["Add"]["7C436110-AB2A-4BBB-A880-FE41995C9F82"]["boot-args"])
    print("  verify entries:", [e["Name"] for e in v["Misc"]["Boot"]["Entries"]])
    print("  verify Timeout:", v["Misc"]["Boot"].get("Timeout"), "PickerMode:", v["Misc"]["Boot"].get("PickerMode"))
    print("  verify Kernel.Block:", [b["Identifier"] for b in v.get("Kernel", {}).get("Block", []) if b.get("Enabled")])

print("=" * 70)
print("done")
