import plistlib, os
G = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
d = r"C:\Projects\hackintosh-amd\_work\rmfix"
for tag in ("OC", "BOOT"):
    p = os.path.join(d, tag + ".plist")
    cfg = plistlib.load(open(p, "rb"))
    dl = list(cfg["NVRAM"]["Delete"].get(G, []))
    # restore the three entries my broken PlistBuddy run wiped, then add the flag
    for k in ("boot-args", "ForceDisplayRotationInEFI", "csr-active-config", "nullmoth-remove"):
        if k not in dl:
            dl.append(k)
    cfg["NVRAM"]["Delete"][G] = dl
    with open(p, "wb") as f:
        plistlib.dump(cfg, f, fmt=plistlib.FMT_XML, sort_keys=True)
    v = plistlib.load(open(p, "rb"))
    raw = open(p, "rb").read()
    print(tag, "Delete =", v["NVRAM"]["Delete"][G])
    print("   boot-args:", v["NVRAM"]["Add"][G]["boot-args"])
    print("   bytes:", len(raw), "BOM:", raw[:3] == b"\xef\xbb\xbf")
