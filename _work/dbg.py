import plistlib
for name,p in [("stick BOOT", r"C:\Projects\hackintosh-amd\_work\safe-baseline\BOOT-config.plist")]:
    d = plistlib.load(open(p,"rb"))
    print(name, "Misc.Debug:")
    for k,v in d.get("Misc",{}).get("Debug",{}).items():
        print("   ", k, "=", repr(v))
