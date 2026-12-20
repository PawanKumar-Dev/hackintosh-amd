"""Verify the backup of the Ryzen PC's USB stick before it is disconnected.

Three independent checks:
  1. every file in the backup still hashes to what BACKUP-MANIFEST.txt says
  2. nothing in the backup is missing from the manifest (no silent gaps)
  3. every file still matches the ORIGINAL on the stick, byte for byte
"""
import hashlib, os, re, sys, time

BACKUP = r"F:\ThinkPad-Project\RyzenStick-Backup"
MANIFEST = os.path.join(BACKUP, "BACKUP-MANIFEST.txt")
AREAS = {"MACOSOC-EFI": r"D:\EFI", "MACOS-SETUP": "E:\\"}
SKIP_TOP = {".fseventsd", ".Spotlight-V100", "System Volume Information", "$RECYCLE.BIN"}

fails = []
t0 = time.time()


def ok(m):
    print("  PASS  " + m)


def bad(m):
    fails.append(m)
    print("  FAIL  " + m)


def lp(path):
    """long-path-safe absolute path (Windows caps normal paths at 260 chars)"""
    if path.startswith("\\\\?\\"):
        return path
    return "\\\\?\\" + os.path.abspath(path)


def sha(path):
    h = hashlib.sha256()
    with open(lp(path), "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


print("=== the backup ===")
for d in ("MACOSOC-EFI", "MACOS-SETUP", "repo-critical"):
    p = os.path.join(BACKUP, d)
    print("  %-16s %s" % (d, "present" if os.path.isdir(p) else "MISSING"))
    if not os.path.isdir(p):
        bad("%s is missing from the backup" % d)
for f in ("BACKUP-MANIFEST.txt", "backup-progress.log"):
    p = os.path.join(BACKUP, f)
    print("  %-16s %s" % (f, "%d bytes" % os.path.getsize(p) if os.path.exists(p) else "MISSING"))

if not os.path.exists(MANIFEST):
    print("no manifest - cannot verify")
    sys.exit(2)

# ---- read the manifest
entries = {}
for line in open(MANIFEST, encoding="utf-8"):
    m = re.match(r"^([0-9a-f]{64})\s+(.+)$", line.strip())
    if m:
        entries[m.group(2)] = m.group(1)
print("\n=== 1. the manifest against the backup on disk ===")
print("  %d entries in the manifest" % len(entries))

missing, mismatch = [], []
for i, (rel, want) in enumerate(entries.items(), 1):
    area, _, path = rel.partition("\\")
    p = os.path.join(BACKUP, area, path)
    if not os.path.exists(lp(p)):
        missing.append(rel)
        continue
    if sha(p) != want:
        mismatch.append(rel)
    if i % 250 == 0:
        print("    ... %d files checked" % i)

if missing:
    bad("%d file(s) listed in the manifest are not in the backup: %s" % (len(missing), missing[:5]))
else:
    ok("every one of the %d manifest entries is present and hashes correctly" % len(entries))
if mismatch:
    bad("%d file(s) differ from the manifest: %s" % (len(mismatch), mismatch[:5]))
else:
    ok("no file in the backup differs from its recorded hash")

# ---- nothing in the backup may be outside the manifest
print("\n=== 2. anything in the backup that the manifest does not list ===")
on_disk = set()
for area in ("MACOSOC-EFI", "MACOS-SETUP"):
    root = os.path.join(BACKUP, area)
    for dirpath, dirnames, filenames in os.walk(root):
        for f in filenames:
            rel = os.path.relpath(os.path.join(dirpath, f), root)
            on_disk.add(area + "\\" + rel)
unlisted = sorted(on_disk - set(entries))
if unlisted:
    bad("%d file(s) in the backup are not in the manifest: %s" % (len(unlisted), unlisted[:5]))
else:
    ok("the backup contains nothing beyond the manifest (%d files)" % len(on_disk))

# ---- the original stick
print("\n=== 3. the backup against the original stick ===")
for area, src in AREAS.items():
    n = ok_n = 0
    bads = []
    for rel, want in entries.items():
        a, _, path = rel.partition("\\")
        if a != area:
            continue
        s = os.path.join(src, path)
        if not os.path.exists(lp(s)):
            bads.append("missing on the stick: " + path)
            continue
        n += 1
        if sha(s) != want:
            bads.append("differs: " + path)
    if bads:
        bad("%s: %d problem(s) - %s" % (area, len(bads), bads[:3]))
    else:
        ok("%s: %d files identical to the original" % (area, n))

print("\n=== summary ===")
print("  checked in %d seconds" % (time.time() - t0))
print("  FAILURES: %d" % len(fails))
for f in fails:
    print("  - " + f)
sys.exit(1 if fails else 0)
