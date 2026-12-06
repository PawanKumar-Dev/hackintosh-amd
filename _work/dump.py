import plistlib, json, sys
p = r"C:\Projects\hackintosh-amd\_work\config-stick.plist"
d = plistlib.load(open(p,"rb"))
print("== MISC.BOOT ==")
mb = d.get("Misc",{}).get("Boot",{})
for k in ("PickerMode","Timeout","ShowPicker","PollAppleHotKeys","LauncherOption","LauncherPath","ScanPolicy","BootProtect"):
    if k in mb: print(f"  {k} = {mb[k]!r}")
print("  Entries:")
for i,e in enumerate(mb.get("Entries",[])):
    print(f"   [{i}] {e.get('Name')!r} path={e.get('Path')!r}")
    for k,v in e.items():
        if k not in ("Name","Path"): print(f"        {k} = {v!r}")
print()
print("== NVRAM ==")
nv = d.get("NVRAM",{})
for sec in ("Add","Delete"):
    if sec in nv:
        for guid, entries in nv[sec].items():
            print(f"  {sec}[{guid}]")
            if isinstance(entries,dict):
                for k,v in entries.items():
                    print(f"     {k} = {v!r}")
            else:
                print(f"     {entries!r}")
print()
print("== KERNEL.BLOCK ==")
print("  ", d.get("Kernel",{}).get("Block",{}))
print("== KERNEL.QUIRKS ==")
for k,v in d.get("Kernel",{}).get("Quirks",{}).items():
    print(f"  {k} = {v!r}")
print()
print("== ACPI.ADD ==")
for a in d.get("ACPI",{}).get("Add",[]):
    print("  ", a)
print("== TOOLS ==")
for t in d.get("Tools",[]):
    print("  ", {k:v for k,v in t.items() if k in ("Name","Path","Arguments","Enabled")})
print("== SEC ==")
print("  ", d.get("Misc",{}).get("Security",{}))
