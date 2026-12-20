"""Extract the downloaded kext archives into a staging folder and report what
each one contains."""
import os, shutil, zipfile, glob

SRC = r"C:\Projects\hackintosh-amd\_work\thinkpad\kexts"
DST = r"C:\Projects\hackintosh-amd\_work\thinkpad\staging"

if os.path.isdir(DST):
    shutil.rmtree(DST, ignore_errors=True)
os.makedirs(DST, exist_ok=True)

for z in sorted(glob.glob(os.path.join(SRC, "*.zip"))):
    name = os.path.basename(z)
    target = os.path.join(DST, name[:-4])
    try:
        with zipfile.ZipFile(z) as zf:
            zf.extractall(target)
    except Exception as e:
        print("FAIL  %-58s %s" % (name, e))
        continue
    # find the .kext bundles inside
    bundles = []
    for root, dirs, files in os.walk(target):
        for d in list(dirs):
            if d.endswith(".kext"):
                bundles.append(os.path.join(root, d))
    rel = [os.path.relpath(b, target) for b in bundles]
    print("%-58s -> %s" % (name, ", ".join(sorted(set(rel))) or "(no .kext)"))

print()
print("=== staging tree (kext bundles) ===")
for root, dirs, files in os.walk(DST):
    for d in sorted(dirs):
        if d.endswith(".kext"):
            info = os.path.join(root, d, "Contents", "Info.plist")
            ver = ""
            if os.path.exists(info):
                import plistlib
                p = plistlib.load(open(info, "rb"))
                ver = "%s %s" % (p.get("CFBundleIdentifier", "?"), p.get("CFBundleVersion", "?"))
            print("  %-58s %s" % (os.path.relpath(os.path.join(root, d), DST), ver))
