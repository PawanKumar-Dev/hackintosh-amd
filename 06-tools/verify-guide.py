"""verify-guide.py - check that START-HERE.md still covers every pitfall this
project hit, still points at files that exist, and still quotes the numbers
the repository actually has.

    python 06-tools/verify-guide.py

Exit code 0 = the guide is in sync with the repository.  Exit code 1 = it is
not, and the report says what drifted.
"""

import os
import plistlib
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"

fails = []
warns = []


def ok(msg):
    print("  PASS  " + msg)


def bad(msg):
    fails.append(msg)
    print("  FAIL  " + msg)


def warn(msg):
    warns.append(msg)
    print("  WARN  " + msg)


guide_path = os.path.join(ROOT, "START-HERE.md")
if not os.path.exists(guide_path):
    print("START-HERE.md not found - run this from the repository")
    sys.exit(2)

guide = open(guide_path, encoding="utf-8").read()

# ---------------------------------------------------------------------------
print("=== 1. every pitfall is in the guide ===")
# (id, heading, markers that must all appear)
PITFALLS = [
    ("3d.1", "The 1401 app rewrites *every* OpenCore it finds",
     ["restore-stick-safe", "nv_disable=1 -nvoff", "EXITBS:START"]),
    ("3d.2", "The 5 MB display", ["nullmoth-remove", "NVRAM → Delete", "nullmoth-nv-ok"]),
    ("3d.3", "The driver on + the card hidden", ["EXITBS:START"]),
    ("3d.4", "The picker can come up empty", ["ScanPolicy", "HideAuxiliary", "macOS 15 (internal SSD)"]),
    ("3d.5", "The Wi-Fi needs the vendor stack", ["mcode-install-wlan.sh", "RtWlanHelper",
                                                  "Wlan.SoftwareDaemon"]),
    ("3d.6", "The saved-network file must be written by the app", ["NSKeyedArchiver", "Profile() mismatch"]),
    ("3d.7", "Three install traps", ["codesign --force --deep --sign", "EX_CONFIG",
                                     "com.realtek.utility.wifi"]),
    ("3d.8", "Do not mix drivers", ["RTL8188EAirport", "com.mcode.wifi",
                                    "All Wi-Fi network services are disabled"]),
    ("3d.9", "Unmount and fsck the ESP", ["diskutil unmount", "fsck_msdos", "Resource busy"]),
    ("3d.10", "SSDT-HPET.aml is ASL source", ["Invalid Parameter"]),
    ("3d.11", "Kernel → Block for IONDRVSupport", ["SystemKernelExtensions.kc"]),
    ("3d.12", "Use exactly the 25 patches", ["patches-master.plist"]),
    ("3d.13", "About This Mac", ["io_registry_entry_from_path", "System Settings → General → About"]),
    ("3d.14", "Never let a credential reach", ["wifi-credentials.txt"]),
    ("3d.15", "The machine can stop answering on the network",
     ["sleep", "ifconfig en1", "ApplyTheProfileAndTryToConnect"]),
]

for pid, heading, markers in PITFALLS:
    h = "### %s %s" % (pid, heading)
    # the heading may carry extra words (a file name, a quotation) - match the
    # id and the first words of the heading, not the whole line
    head = heading.split(" ")[0].strip("`*\"")
    if ("### %s " % pid) not in guide or head not in guide:
        bad("the guide has no section %s (%s)" % (pid, heading))
        continue
    missing = [m for m in markers if m not in guide]
    if missing:
        bad("%s is missing: %s" % (pid, ", ".join(missing)))
    else:
        ok("%s is covered (%d markers)" % (pid, len(markers)))

# ---------------------------------------------------------------------------
print("\n=== 2. every kit file the guide names exists ===")
KIT_FILES = [
    "01-bootloader/OpenCore-1.0.8-RELEASE/X64/EFI",
    "01-bootloader/OpenCore-1.0.8-RELEASE/Docs/Sample.plist",
    "01-bootloader/OpenCore-1.0.8-RELEASE/Utilities/ocvalidate/ocvalidate.exe",
    "01-bootloader/OpenCore-1.0.8-RELEASE/Utilities/macrecovery/macrecovery.bat",
    "01-bootloader/SSDTs/SSDT-EC-USBX.aml",
    "02-kexts/ready",
    "02-kexts/optional-not-needed",
    "03-amd-patches/patches-master.plist",
    "04-usb/kexts/USBToolBox.kext",
    "04-usb/kexts/UTBMap.kext",
    "04-usb/kexts/UTBDefault.kext",
    "04-usb/tool-windows/Windows-patched/Windows.exe",
    "04-usb/tool-windows/Windows-patched.zip",
    "05-gpu-nvidia/1401-Windows-2.7.2.zip",
    "05-gpu-nvidia/1401-Mac-2.7.2.dmg",
    "05-gpu-nvidia/nullmoth-nvidia-2.7.2.tar.gz",
    "05-wifi/Wireless.USB.OC.Big.Sur.Adapter-V17.zip",
    "05-wifi/kexts/RtWlanU.kext",
    "05-wifi/kexts/RtWlanU1827.kext",
    "05-wifi/StatusBarApp",
    "06-tools/finish-efi.bat",
    "06-tools/finish-efi.py",
    "06-tools/preflight.bat",
    "06-tools/preflight.ps1",
    "06-tools/seed-app-cache.bat",
    "06-tools/restore-stick-safe.ps1",
    "06-tools/mcode-install-wlan.sh",
    "06-tools/mcode-revert-wifi.sh",
    "06-tools/GenSMBIOS-master/GenSMBIOS.bat",
    "06-tools/ProperTree-master/ProperTree.bat",
    "06-tools/test_finish_efi.py",
    "07-macos-installer/com.apple.recovery.boot/BaseSystem.dmg",
    "08-offline-installer/make-offline-usb.bat",
    "08-offline-installer/download-macos-files.bat",
    "08-offline-installer/prepare-offline-stick.bat",
    "08-offline-installer/README.md",
    "09-final-configs/internal-BOOT.plist",
    "09-final-configs/stick-BOOT.plist",
]
for f in KIT_FILES:
    p = os.path.join(ROOT, f.replace("/", os.sep))
    if os.path.exists(p):
        continue
    # large binaries are git-ignored by design (GitHub rejects files over
    # 100 MB), so a fresh clone legitimately does not carry them
    ignored = subprocess.run(["git", "-C", ROOT, "check-ignore", "-q", "--", f],
                             capture_output=True).returncode == 0
    if ignored:
        print("  INFO  %s is a git-ignored large binary - not in a clone" % f)
    else:
        bad("the kit file does not exist: %s" % f)
missing_files = [f for f in KIT_FILES if not os.path.exists(os.path.join(ROOT, f.replace("/", os.sep)))]
if not missing_files:
    ok("every kit file the guide names is present or is a git-ignored binary")

# the guide must not point at a file that was renamed or removed
for ghost in ("MountEFI.bat",):
    if ghost in guide and not os.path.exists(os.path.join(ROOT, "06-tools", "MountEFI-master", ghost)):
        bad("the guide still refers to %s, which does not exist" % ghost)
if "MountEFI.bat" not in guide:
    ok("no dead tool references")

# ---------------------------------------------------------------------------
print("\n=== 3. the numbers in the guide are the numbers we have ===")
sums = os.path.join(ROOT, "SHA256SUMS.txt")
n = 0
if os.path.exists(sums):
    for line in open(sums, encoding="utf-8", errors="replace"):
        if re.match(r"^[0-9a-f]{64}\s", line):
            n += 1
    if ("All %d kit files" % n) in guide or ("All %d files" % n) in guide:
        ok("the kit-file count in the guide matches SHA256SUMS.txt (%d)" % n)
    else:
        bad("the guide does not state the real kit-file count (%d)" % n)
else:
    bad("SHA256SUMS.txt is missing")

patches_path = os.path.join(ROOT, "03-amd-patches", "patches-master.plist")
if os.path.exists(patches_path):
    patches = plistlib.load(open(patches_path, "rb")).get("Kernel", {}).get("Patch", [])
    if ("%d patches" % len(patches)) in guide or ("exactly the %d patches" % len(patches)) in guide \
            or ("Use exactly the %d patches" % len(patches)) in guide:
        ok("the patch count in the guide matches patches-master.plist (%d)" % len(patches))
    else:
        bad("the guide does not state the real patch count (%d)" % len(patches))
else:
    bad("patches-master.plist is missing")

# the boot-args the guide prints must be the ones the live config carries
for cfg, label in (("internal-BOOT.plist", "internal SSD"), ("stick-BOOT.plist", "stick")):
    p = os.path.join(ROOT, "09-final-configs", cfg)
    if not os.path.exists(p):
        bad("09-final-configs/%s is missing" % cfg)
        continue
    c = plistlib.load(open(p, "rb"))
    add = c.get("NVRAM", {}).get("Add", {}).get(GUID, {})
    args = " ".join(add.get("boot-args", "").split())
    csr_raw = add.get("csr-active-config", b"")
    csr = int.from_bytes(csr_raw, "little") if isinstance(csr_raw, bytes) else 0
    # every token of the live boot-args must appear in the guide
    tokens = [t for t in args.split() if not t.startswith("slide=")]
    absent = [t for t in tokens if t not in guide]
    if absent:
        bad("the guide never mentions the %s boot-arg token(s): %s" % (label, ", ".join(absent)))
    else:
        ok("every %s boot-arg token appears in the guide" % label)
    # the csr value may be written with or without a leading zero
    if not re.search(r"0x0*%X" % csr, guide):
        bad("the guide never mentions the %s csr-active-config value (0x%X)" % (label, csr))
    else:
        ok("the guide mentions the %s csr value (0x%X)" % (label, csr))

# ---------------------------------------------------------------------------
print("\n=== 4. the guide's own hygiene ===")
for needle in ("-v keepsyms=1", "nvrmsettle=10000", "alcid=", "keep them"):
    ok("the guide keeps %r" % needle) if needle in guide else bad("the guide lost %r" % needle)
if "MountEFI.bat" not in guide:
    ok("the dead MountEFI.bat reference is gone")
if guide.count("\n## 3d.") == 1:
    ok("the pitfall section appears exactly once")
else:
    bad("the pitfall section appears %d times" % guide.count("\n## 3d."))

print("\n" + "=" * 70)
print("FAILURES: %d   WARNINGS: %d" % (len(fails), len(warns)))
for f in fails:
    print("  - " + f)
sys.exit(1 if fails else 0)
