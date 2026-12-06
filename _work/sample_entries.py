import plistlib
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Sample.plist"
d = plistlib.load(open(p,"rb"))
ents = d.get("Misc",{}).get("Boot",{}).get("Entries",[])
print("sample custom entries:", len(ents))
for e in ents[:8]:
    print("  Name:", e.get("Name"))
    print("    Path:", repr(e.get("Path")))
    print("    Arch:", e.get("Arch"), "| Enabled:", e.get("Enabled"))
    print("    other keys:", [k for k in e if k not in ("Name","Path","Arch","Enabled")])
