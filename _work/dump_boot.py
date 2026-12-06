import plistlib
p = r"D:\EFI\BOOT\config.plist"
d = plistlib.load(open(p,"rb"))
mb = d.get("Misc",{}).get("Boot",{})
print("PICKER:", {k:mb.get(k) for k in ("PickerMode","Timeout","ShowPicker","PollAppleHotKeys")})
print("ENTRIES:")
for i,e in enumerate(mb.get("Entries",[])):
    print(f"  [{i}] {e.get('Name')!r}")
    for k,v in e.items():
        if k!="Name": print(f"       {k} = {v!r}")
print("NVRAM Add 7C436110:")
for g,ents in d.get("NVRAM",{}).get("Add",{}).items():
    if g.startswith("7C436110"):
        for k,v in ents.items(): print(f"   {k} = {v!r}")
print("NVRAM Delete 7C436110:")
for g,ents in d.get("NVRAM",{}).get("Delete",{}).items():
    if g.startswith("7C436110"): print("   ", ents)
print("TOOLS:")
for i,t in enumerate(d.get("Tools",[])):
    print(f"  [{i}]", {k:v for k,v in t.items() if k in ("Name","Path","Arguments","Enabled")})
print("ACPI.Add:")
for a in d.get("ACPI",{}).get("Add",[]): print("   ",a)
print("Kernel.Block:", d.get("Kernel",{}).get("Block"))
q = d.get("Kernel",{}).get("Quirks",{})
print("Quirks subset:", {k:q.get(k) for k in ("ProvideCurrentCpuInfo","ProvideCpuGdt","ResizeGpuBars","ResizeAppleGpuBars") if k in q})
