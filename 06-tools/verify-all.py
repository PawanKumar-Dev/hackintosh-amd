import plistlib, os, sys, hashlib, subprocess

GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
OK, BAD = [], []

def chk(cond, label, detail=""):
    (OK if cond else BAD).append((label, detail))
    print(("  PASS  " if cond else "  FAIL  ") + label + ((" | " + detail) if detail else ""))

def load(p):
    with open(p, "rb") as f:
        return plistlib.load(f)

def sha(p):
    return hashlib.sha256(open(p, "rb").read()).hexdigest()[:16]

def ba(d):
    return d["NVRAM"]["Add"][GUID].get("boot-args", "")

GPU_ARGS = ["nvfb=1", "nvaccel=1", "nvfbheads=4", "-nvkmsnosmooth",
            "amfi_get_out_of_my_way=0x1", "amfi=0x80",
            "ipc_control_port_options=0", "nvrmsettle=10000"]

print("=" * 78)
print("A. USB STICK OpenCore  (Rule 1: must stay GPU-free)")
print("=" * 78)
stick_base = r"D:\EFI"
for tag in ("BOOT", "OC"):
    p = os.path.join(stick_base, tag, "config.plist")
    print("-- %s --" % p)
    d = load(p)
    args = ba(d)
    chk("-v" in args.split(), "%s: verbose -v kept" % tag, args)
    found = [g for g in GPU_ARGS if g in args]
    chk(not found, "%s: NO GPU boot-args" % tag, ("found: " + ",".join(found)) if found else "clean")
    chk("nv_disable=1" in args, "%s: nv_disable=1 present" % tag)
    chk("-nvoff" in args, "%s: -nvoff present (driver stays off)" % tag)
    dele = d["NVRAM"].get("Delete", {}).get(GUID, [])
    chk("nullmoth-remove" not in dele, "%s: nullmoth-remove NOT in NVRAM->Delete" % tag, str(dele))
    csr = d["NVRAM"]["Add"][GUID].get("csr-active-config")
    chk(csr is not None, "%s: csr-active-config present (baseline value kept)" % tag,
        (("0x%04X" % int.from_bytes(csr, "little")) if csr else "absent"))
    q = d["Kernel"].get("Quirks", {})
    chk(not q.get("ResizeGpuBars"), "%s: ResizeGpuBars off" % tag, str(q.get("ResizeGpuBars")))
    chk(not q.get("ResizeAppleGpuBars"), "%s: ResizeAppleGpuBars off" % tag, str(q.get("ResizeAppleGpuBars")))
    chk(d["Misc"]["Security"].get("ScanPolicy") == 0, "%s: ScanPolicy = 0" % tag,
        str(d["Misc"]["Security"].get("ScanPolicy")))
    chk(d["Misc"]["Boot"].get("HideAuxiliary") is False, "%s: HideAuxiliary = False (full picker)" % tag,
        str(d["Misc"]["Boot"].get("HideAuxiliary")))
    paths = [a.get("BundlePath") for a in d["Kernel"]["Add"]]
    chk("RtWlanU.kext" in paths, "%s: RtWlanU.kext injected" % tag)
    chk("RtWlanU1827.kext" in paths, "%s: RtWlanU1827.kext injected" % tag)
    chk("RTL8188EAirport.kext" not in paths, "%s: native kext NOT injected on the stick" % tag)

for sub in ("BOOT", "OC"):
    kd = os.path.join(stick_base, sub, "Kexts")
    names = sorted(os.listdir(kd)) if os.path.isdir(kd) else []
    chk("RtWlanU.kext" in names and "RtWlanU1827.kext" in names,
        "stick EFI/%s/Kexts: vendor kext files present" % sub)
    chk("RTL8188EAirport.kext" not in names,
        "stick EFI/%s/Kexts: no native kext file" % sub)

print()
print("=" * 78)
print("B. BASELINE COPIES (the fallback must be restorable)")
print("=" * 78)
pairs = [(r"E:\safe-baseline\BOOT-config.plist", r"D:\EFI\BOOT\config.plist"),
         (r"E:\safe-baseline\OC-config.plist",   r"D:\EFI\OC\config.plist")]
for b, c in pairs:
    if os.path.exists(b):
        bd = load(b)
        chk("-v" in ba(bd).split(), "baseline %s: has -v" % os.path.basename(b))
        chk(not [g for g in GPU_ARGS if g in ba(bd)], "baseline %s: GPU-free" % os.path.basename(b))
        same = sha(b) == sha(c)
        chk(same, "baseline %s == live stick config" % os.path.basename(b),
            "baseline %s / live %s" % (sha(b), sha(c)))
    else:
        chk(False, "baseline file missing", b)

for p in (r"C:\Projects\hackintosh-amd\_work\safe-baseline\BOOT-config.plist",
          r"C:\Projects\hackintosh-amd\_work\safe-baseline\OC-config.plist"):
    chk(os.path.exists(p), "Lenovo copy present", p)
    if os.path.exists(p):
        d = load(p)
        chk("-v" in ba(d).split() and not [g for g in GPU_ARGS if g in ba(d)],
            "Lenovo baseline GPU-free and verbose", os.path.basename(p))

print()
print("=" * 78)
print("C. INTERNAL SSD config (cached copy of the ESP that was installed)")
print("=" * 78)
EXPECT_ARGS = ("-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 "
               "nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 "
               "ipc_control_port_options=0 nvrmsettle=10000")
for tag in ("BOOT", "OC"):
    p = os.path.join(r"C:\Projects\hackintosh-amd\_work\live", "%s-config.plist" % tag)
    if not os.path.exists(p):
        chk(False, "%s cached config missing" % tag, p)
        continue
    d = load(p)
    args = ba(d)
    chk(args == EXPECT_ARGS, "%s: GPU boot-args exact" % tag, args)
    chk("-v" in args.split(), "%s: -v kept" % tag)
    csr = d["NVRAM"]["Add"][GUID].get("csr-active-config")
    val = int.from_bytes(csr, "little") if csr else -1
    chk(val == 0x0A43, "%s: csr-active-config = 0x0A43" % tag, "0x%04X" % val)
    dele = d["NVRAM"].get("Delete", {}).get(GUID, [])
    for want in ("boot-args", "ForceDisplayRotationInEFI", "csr-active-config", "nullmoth-remove"):
        chk(want in dele, "%s: NVRAM->Delete contains %s" % (tag, want), str(dele))
    chk(d["Misc"]["Security"].get("ScanPolicy") == 0, "%s: ScanPolicy = 0" % tag,
        str(d["Misc"]["Security"].get("ScanPolicy")))
    chk(d["Misc"]["Boot"].get("HideAuxiliary") is True, "%s: HideAuxiliary = True" % tag,
        str(d["Misc"]["Boot"].get("HideAuxiliary")))
    paths = [a.get("BundlePath") for a in d["Kernel"]["Add"]]
    chk("RTL8188EAirport.kext" in paths, "%s: native kext in Kernel->Add" % tag)
    chk("RtWlanU.kext" not in paths and "RtWlanU1827.kext" not in paths,
        "%s: no vendor kext injected" % tag)
    entries = [e.get("Name") for e in d["Misc"]["Boot"].get("Entries", [])]
    chk(any("internal SSD" in (n or "") for n in entries), "%s: custom macOS entry present" % tag,
        str(entries))
    hpet = [a.get("Enabled") for a in d["ACPI"]["Add"] if a.get("Path") == "SSDT-HPET.aml"]
    chk(hpet == [False], "%s: SSDT-HPET.aml disabled" % tag, str(hpet))
    blocks = [(b.get("Identifier"), b.get("Strategy")) for b in d["Kernel"].get("Block", [])]
    chk(any(b[0] == "com.apple.iokit.IONDRVSupport" for b in blocks),
        "%s: IONDRVSupport block entry present" % tag, str(blocks))

print()
print("=" * 78)
print("D. STAGED SCRIPTS ON THE STICK (E:)")
print("=" * 78)
for f in ("mcode-up.sh", "mcode-revert-wifi.sh", "mcode-native-wifi-reload.sh", "mcode-remote-diag.sh"):
    p = "E:\\" + f
    if not os.path.exists(p):
        chk(False, "missing on stick", f)
        continue
    b = open(p, "rb").read()
    chk(b[:3] != b"\xef\xbb\xbf", "%s: no BOM" % f)
    chk(b"\r\n" not in b, "%s: LF line endings" % f)
    chk(b.startswith(b"#!/bin/bash"), "%s: shebang" % f)
    chk(len(b) > 100, "%s: non-empty" % f, "%d bytes" % len(b))

print()
print("=" * 78)
print("E. REPO")
print("=" * 78)
def git(*a):
    return subprocess.run(["git", "-C", r"C:\Projects\hackintosh-amd"] + list(a),
                          capture_output=True, text=True).stdout.strip()
st = git("status", "--short")
print("  git status:\n" + (("\n".join("    " + l for l in st.splitlines())) if st else "    (clean)"))
log = git("log", "--oneline", "-5")
print("  last commits:\n" + "\n".join("    " + l for l in log.splitlines()))
unpushed = git("log", "origin/main..HEAD", "--oneline")
print("  unpushed vs origin/main:", unpushed if unpushed else "(none - in sync)")
for f in ("AGENTS.md", "PROJECT-HISTORY.md"):
    p = os.path.join(r"C:\Projects\hackintosh-amd", f)
    chk(os.path.exists(p), "%s present" % f, "%d bytes" % (os.path.getsize(p) if os.path.exists(p) else 0))

print()
print("=" * 78)
print("SUMMARY: %d passed, %d failed" % (len(OK), len(BAD)))
for l, dtl in BAD:
    print("  FAILED: " + l + ((" | " + dtl) if dtl else ""))
