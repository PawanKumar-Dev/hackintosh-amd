import plistlib
for tag,p in [("internal OC", r"C:\Projects\hackintosh-amd\_work\rmfix\OC.plist"),
              ("internal BOOT", r"C:\Projects\hackintosh-amd\_work\rmfix\BOOT.plist")]:
    d = plistlib.load(open(p,"rb"))
    sec = d["Misc"]["Security"]
    mb = d["Misc"]["Boot"]
    print(tag)
    print("   ScanPolicy        :", sec.get("ScanPolicy"))
    print("   DmgLoading        :", sec.get("DmgLoading"))
    print("   BlacklistAppleUpdate:", sec.get("BlacklistAppleUpdate"))
    print("   Misc.Boot.Entries :", [e.get("Name") for e in mb.get("Entries",[])])
    print("   Tools             :", [t.get("Name") for t in d.get("Tools",[])])
