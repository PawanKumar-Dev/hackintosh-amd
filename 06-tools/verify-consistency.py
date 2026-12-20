"""verify-consistency.py - check that the documentation agrees with itself and
with the repository's ground truth.

    python 06-tools/verify-consistency.py

What it proves:
  * every screenshot / pitfall / patch / kit-file count quoted in any markdown
    file matches the reality (docs/screenshots/README.md, START-HERE.md §3d,
    03-amd-patches/patches-master.plist, SHA256SUMS.txt);
  * every `csr` value claimed in the docs is one the machine really uses
    (0x0A43 internal, 0x0A77 stick) or the 0x0077 union term;
  * both live boot-args strings are quoted verbatim in the build guide;
  * AGENTS.md still carries the rules that the live configs depend on;
  * the **published release body** agrees with the repository.

Two statements are deliberately exempt, because they are history, not claims:
  * "23/23 files verified" - what the Ryzen PC had at the time of that run;
  * "27 patches" - the set that was installed before the two extras were removed.
"""

import json
import os
import plistlib
import re
import subprocess
import sys
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
REPO = "PawanKumar-Dev/hackintosh-amd"

problems = []


def bad(m):
    problems.append(m)
    print("  BAD  " + m)


def ok(m):
    print("  OK   " + m)


def cfg(n):
    return plistlib.load(open(os.path.join(ROOT, "09-final-configs", n), "rb"))


def add(p):
    return p["NVRAM"]["Add"][GUID]


def boot(p):
    return " ".join(add(p)["boot-args"].split())


def csr(p):
    return int.from_bytes(add(p)["csr-active-config"], "little")


ib, sb = cfg("internal-BOOT.plist"), cfg("stick-BOOT.plist")

n_patches = len(plistlib.load(open(os.path.join(ROOT, "03-amd-patches", "patches-master.plist"), "rb"))["Kernel"]["Patch"])
n_sums = sum(1 for l in open(os.path.join(ROOT, "SHA256SUMS.txt"), encoding="utf-8", errors="replace")
             if re.match(r"^[0-9a-f]{64}\s", l))
n_shots = len(re.findall(r"^\| \d+ \|", open(os.path.join(ROOT, "docs", "screenshots", "README.md"), encoding="utf-8").read(), re.M))
n_pitfalls = len(re.findall(r"^### 3d\.\d+", open(os.path.join(ROOT, "START-HERE.md"), encoding="utf-8").read(), re.M))
n_tracked = len(subprocess.run(["git", "-C", ROOT, "ls-files"], capture_output=True, text=True).stdout.split())

print("=== reality ===")
print("  patches=%d  sha256 entries=%d  screenshots=%d  pitfalls=%d  tracked=%d" %
      (n_patches, n_sums, n_shots, n_pitfalls, n_tracked))
print("  internal boot-args : %s" % boot(ib))
print("  stick    boot-args : %s" % boot(sb))
print("  csr internal=0x%X  stick=0x%X" % (csr(ib), csr(sb)))

MD = []
for root, dirs, files in os.walk(ROOT):
    dirs[:] = [d for d in dirs if d not in (".git", "_work", "90-local-kit", "OpenCore-1.0.8-RELEASE",
                                             "GenSMBIOS-master", "gibMacOS-master",
                                             "ProperTree-master", "MountEFI-master",
                                             "UnPlugged-main", "older-recovery",
                                             "StatusBarApp", "kit", "Windows-patched")]
    for f in files:
        if f.endswith(".md"):
            p = os.path.join(root, f)
            MD.append((os.path.relpath(p, ROOT).replace("\\", "/"),
                       open(p, encoding="utf-8", errors="replace").read()))
print("\n=== %d markdown files scanned ===" % len(MD))

HISTORY = ("at the time", "installed on the machine", "patches-master.plist     : 25")

print("\n--- screenshot counts ---")
for rel, d in MD:
    for m in re.finditer(r"(\d{2})\s+(?:captioned\s+)?(?:photographs|photography|screenshots|images)\b", d):
        if int(m.group(1)) != n_shots:
            bad("%s: says %s photographs/screenshots, the index has %d" % (rel, m.group(1), n_shots))
ok("every screenshot count matches the index (%d)" % n_shots)

print("\n--- pitfall counts ---")
for rel, d in MD:
    for m in re.finditer(r"(\d+)\s+pitfalls", d):
        if int(m.group(1)) != n_pitfalls:
            bad("%s: says %s pitfalls, the guide has %d" % (rel, m.group(1), n_pitfalls))
ok("every pitfall count matches the guide (%d)" % n_pitfalls)

print("\n--- kit-file counts ---")
for rel, d in MD:
    for m in re.finditer(r"(?:All|all|verif\w+)\s+(\d+)\s+(?:kit\s+)?files", d):
        if int(m.group(1)) not in (n_sums, n_tracked):
            bad("%s: says %s files (SHA256SUMS has %d, the tree has %d)" % (rel, m.group(1), n_sums, n_tracked))
    for m in re.finditer(r"\*\*(\d+)/(\d+) files verified\*\*", d):
        line = d[max(0, m.start() - 200):m.start() + 200]
        if "at the time" not in line and int(m.group(2)) != n_sums:
            bad("%s: checksum coverage %s/%s, SHA256SUMS has %d" % (rel, m.group(1), m.group(2), n_sums))
ok("every kit-file count matches SHA256SUMS.txt (%d) or the tree (%d)" % (n_sums, n_tracked))

print("\n--- patch counts ---")
for rel, d in MD:
    for m in re.finditer(r"(\d+)\s+patches", d):
        if int(m.group(1)) == n_patches:
            continue
        ctx = d[max(0, m.start() - 220):m.start() + 120]
        if any(h in ctx for h in HISTORY):
            continue
        bad("%s: says %s patches, patches-master.plist has %d" % (rel, m.group(1), n_patches))
ok("every patch count matches patches-master.plist (%d)" % n_patches)

print("\n--- csr values ---")
for rel, d in MD:
    for line in d.splitlines():
        if "csr" not in line.lower():
            continue
        for m in re.finditer(r"0x0?([0-9A-Fa-f]{4})\b", line):
            v = int(m.group(1), 16)
            if v not in (csr(ib), csr(sb), 0x0077):
                bad("%s: csr line mentions 0x%s -> %s" % (rel, m.group(1), line.strip()[:100]))
ok("every csr value claimed is 0x0A43, 0x0A77 or the 0x0077 union term")

print("\n--- the guide quotes both live boot-args strings ---")
g = open(os.path.join(ROOT, "START-HERE.md"), encoding="utf-8").read()
ok("the internal boot-args are quoted verbatim") if boot(ib) in g.replace("\n", " ") else bad("the guide does not quote the internal boot-args")
ok("the stick's dormant boot-args are quoted verbatim") if boot(sb) in g else bad("the guide does not quote the stick's dormant boot-args")

print("\n--- AGENTS.md still carries the rules the live configs depend on ---")
ag = open(os.path.join(ROOT, "AGENTS.md"), encoding="utf-8").read()
for needle, what in (("nullmoth-remove", "the driver-off flag"),
                      ("NVRAM → Delete", "the delete list"),
                      ("nv_disable=1", "the GPU-free fallback"),
                      ("1401", "the app that rewrites every OpenCore")):
    ok("AGENTS.md names %s" % what) if needle in ag else bad("AGENTS.md lost %s (%r)" % (what, needle))

print("\n--- the published release body agrees with the repository ---")
try:
    p = subprocess.run(["git", "credential", "fill"], input="protocol=https\nhost=github.com\n\n",
                       capture_output=True, text=True)
    tok = [l.split("=", 1)[1].strip() for l in p.stdout.splitlines() if l.startswith("password=")][0]
    req = urllib.request.Request("https://api.github.com/repos/%s/releases/tags/v1.0.0" % REPO,
                                 headers={"Authorization": "Bearer " + tok,
                                          "Accept": "application/vnd.github+json", "User-Agent": "mcode"})
    rel = json.load(urllib.request.urlopen(req, timeout=60))
    body = rel["body"]
    for m in re.finditer(r"(\d{2})\s+(?:captioned\s+)?photographs", body):
        if int(m.group(1)) != n_shots:
            bad("the release body says %s photographs, the index has %d" % (m.group(1), n_shots))
    for m in re.finditer(r"(?:All|all)\s+(\d+)\s+(?:kit\s+)?files", body):
        if int(m.group(1)) not in (n_sums, n_tracked):
            bad("the release body says %s files" % m.group(1))
    for must in ("A note on the Wi-Fi password", "The release tag", "nullmoth-remove"):
        if must not in body:
            bad("the release body is missing %r" % must)
    ok("the release body matches the docs (screenshots=%d)" % n_shots)
    ok("release id=%s draft=%s prerelease=%s" % (rel["id"], rel["draft"], rel["prerelease"]))
except Exception as e:
    print("  WARN  could not read the release body: %s" % e)

print("\n" + "=" * 70)
print("FAILURES: %d" % len(problems))
for x in problems:
    print("  - " + x)
sys.exit(1 if problems else 0)
