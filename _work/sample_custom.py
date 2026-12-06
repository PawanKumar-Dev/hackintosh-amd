import plistlib
for p in [r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\SampleCustom.plist"]:
    d = plistlib.load(open(p,"rb"))
    ents = d.get("Misc",{}).get("Boot",{}).get("Entries",[])
    print(p, "-> entries:", len(ents))
    for e in ents:
        print("  Name:", e.get("Name"))
        print("    Path:", repr(e.get("Path")))
        print("    keys:", sorted(e.keys()))
