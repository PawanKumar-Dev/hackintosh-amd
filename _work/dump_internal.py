import plistlib
for tag,p in [("internal OC", r"C:\Projects\hackintosh-amd\_work\internal\OC-config.plist"),
              ("internal BOOT", r"C:\Projects\hackintosh-amd\_work\internal\BOOT-config.plist")]:
    d = plistlib.load(open(p,"rb"))
    print("="*70); print(tag)
    mb = d.get("Misc",{}).get("Boot",{})
    print("  Picker:", {k:mb.get(k) for k in ("PickerMode","Timeout","ShowPicker","Args")})
    print("  Entries:", [e.get("Name") for e in mb.get("Entries",[])])
    for g,e in d.get("NVRAM",{}).get("Add",{}).items():
        if g.upper().startswith("7C436110"):
            print("  boot-args   :", e.get("boot-args"))
            print("  csr-active  :", e.get("csr-active-config"))
    for g,e in d.get("NVRAM",{}).get("Delete",{}).items():
        if g.upper().startswith("7C436110"): print("  Delete      :", e)
    dbg = d.get("Misc",{}).get("Debug",{})
    print("  Debug.Target:", dbg.get("Target"), "| DisplayLevel:", dbg.get("DisplayLevel"))
    print("  ExposeData  :", d.get("Misc",{}).get("Security",{}).get("ExposeSensitiveData"))
    print("  Kernel.Block:", [(b.get("Identifier"),b.get("Strategy"),b.get("Enabled")) for b in d.get("Kernel",{}).get("Block",[])])
    q=d.get("Kernel",{}).get("Quirks",{})
    print("  Quirks      :", {k:q.get(k) for k in ("ProvideCurrentCpuInfo","ResizeGpuBars","ResizeAppleGpuBars","DwarfEmu","ProvideCpuGdt") if k in q})
    print("  ACPI.Add    :", [(a.get("Path"),a.get("Enabled")) for a in d.get("ACPI",{}).get("Add",[])])
    print("  Tools       :", [(t.get("Name"),t.get("Path"),t.get("Arguments")) for t in d.get("Tools",[])])
    print("  SecureBoot  :", d.get("Misc",{}).get("Security",{}).get("SecureBootModel"), "| Vault:", d.get("Misc",{}).get("Security",{}).get("Vault"))
