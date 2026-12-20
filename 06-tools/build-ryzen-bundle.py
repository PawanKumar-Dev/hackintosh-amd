"""
build-ryzen-bundle.py -- assemble the folder the Ryzen PC actually needs.

The 1401 app erases the external drive, so the kit cannot live there while it
runs. This builds the smallest bundle that has to be on the Ryzen PC for the
app run and the finish-efi step, and nothing more.

Everything else (the offline installer tools, the older recovery, the big
payload) stays on this machine or goes onto the finished drive.
"""

import shutil
import sys
from pathlib import Path

KIT = Path(r"C:\Projects\hackintosh-amd")
OUT = Path(r"C:\Projects\hackintosh-amd\90-local-kit\ryzen-pc-bundle")

WANT_DIRS = [
    "06-tools",
    "04-usb/kexts",
    "01-bootloader/SSDTs",
    "05-wifi",
]
WANT_FILES = [
    "05-gpu-nvidia/1401-Windows-2.7.2.zip",
    "SHA256SUMS.txt",
    "START-HERE.md",
]

# The 1401 app looks for a recovery image in <app>/Recovery BEFORE it asks
# Apple for one ("A recovery image already downloaded elsewhere (1401\Recovery,
# or --recovery-dir) is used first: ... some PCs have no internet at all").
# Staging it here means the app never downloads the 844 MB recovery.
RECOVERY_SRC = "07-macos-installer/com.apple.recovery.boot"
RECOVERY_DST = "1401/Recovery"

# files inside 06-tools that are not needed on the Ryzen PC
SKIP_IN_06 = ("gibMacOS-master", "GenSMBIOS-master", "ProperTree-master",
               "MountEFI-master")


def size_of(path):
    if path.is_file():
        return path.stat().st_size
    return sum(f.stat().st_size for f in path.rglob("*") if f.is_file())


def main():
    if OUT.exists():
        shutil.rmtree(str(OUT))
    OUT.mkdir(parents=True)

    print("building %s" % OUT, flush=True)
    total = 0

    for rel in WANT_FILES:
        src = KIT / rel
        if not src.exists():
            print("  MISSING %s" % rel, flush=True)
            continue
        dst = OUT / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(str(src), str(dst))
        total += dst.stat().st_size
        print("  + %-46s %8.1f MB" % (rel, dst.stat().st_size / 1e6), flush=True)

    for rel in WANT_DIRS:
        src = KIT / rel
        if not src.is_dir():
            print("  MISSING %s" % rel, flush=True)
            continue
        dst = OUT / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        if rel == "06-tools":
            dst.mkdir(parents=True, exist_ok=True)
            for item in sorted(src.iterdir()):
                if item.name in SKIP_IN_06:
                    continue
                if item.is_dir():
                    shutil.copytree(str(item), str(dst / item.name), dirs_exist_ok=True)
                else:
                    shutil.copy2(str(item), str(dst / item.name))
        else:
            shutil.copytree(str(src), str(dst), dirs_exist_ok=True)
        n = size_of(dst)
        total += n
        print("  + %-46s %8.1f MB" % (rel, n / 1e6), flush=True)

    print()
    print("total: %.2f GB" % (total / (1 << 30)), flush=True)

    # stage the recovery image where the app looks for it
    rec_src = KIT / RECOVERY_SRC
    rec_dst = OUT / RECOVERY_DST
    rec_dst.mkdir(parents=True, exist_ok=True)
    for item in sorted(rec_src.iterdir()):
        if item.is_file() and not item.name.startswith("._"):
            shutil.copy2(str(item), str(rec_dst / item.name))
            print("  + %-46s %8.1f MB" % ("%s/%s" % (RECOVERY_DST, item.name),
                                          (rec_dst / item.name).stat().st_size / 1e6), flush=True)
    print()
    print("  The app will use that recovery image instead of downloading one.", flush=True)

    print()
    print("bundle: %s" % OUT, flush=True)
    print()
    print("On the Ryzen PC:", flush=True)
    print("  1. extract 05-gpu-nvidia\\1401-Windows-2.7.2.zip into this folder", flush=True)
    print("     (keep the 1401\\Recovery folder where it is -- the app finds it)", flush=True)
    print("  2. run 1401\\1401.exe as Administrator, picking the 1 TB external drive", flush=True)
    print("  3. cd <bundle>\\06-tools", flush=True)
    print("     finish-efi.bat --wifi <letter of the external drive>", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
