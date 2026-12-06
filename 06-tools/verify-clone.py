"""verify-clone.py - check that a fresh clone of this repository renders and
works: image formats, markdown links and tables, the screenshot index, shell
script hygiene and the python helpers.

    git clone https://github.com/PawanKumar-Dev/hackintosh-amd.git
    python 06-tools/verify-clone.py            # checks the current directory
    python 06-tools/verify-clone.py <path>     # checks another clone

Exit code 0 = everything passed.
"""
import os, re, sys, subprocess

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.getcwd())
BASH = r"C:\Program Files\Git\bin\bash.exe"
fails, warns = [], []


def ok(msg):
    print("  PASS  " + msg)


def bad(msg):
    fails.append(msg)
    print("  FAIL  " + msg)


def warn(msg):
    warns.append(msg)
    print("  WARN  " + msg)


def walk(exts):
    out = []
    for dp, dns, fns in os.walk(ROOT):
        dns[:] = [d for d in dns if d not in (".git", "_work", "__MACOSX")]
        for fn in fns:
            if fn.lower().endswith(exts):
                out.append(os.path.join(dp, fn))
    return out


def md_files():
    return [p for p in walk((".md",))]


print("=== repository under test: %s ===" % ROOT)
if not os.path.isdir(os.path.join(ROOT, ".git")) and len(sys.argv) == 1:
    warn("this does not look like a clone (no .git directory)")

# ------------------------------------------------------------- 1. images
print("\n=== 1. images: format vs extension ===")
magic = [(b"\x89PNG\r\n\x1a\n", ("png",)), (b"\xff\xd8\xff", ("jpg", "jpeg")),
         (b"GIF8", ("gif",)), (b"icns", ("icns",)), (b"icnV", ("icns",)),
         (b"BM", ("bmp",))]
img_count = 0
for p in walk((".png", ".jpg", ".jpeg", ".gif", ".icns")):
    raw = open(p, "rb").read(12)
    ext = p.rsplit(".", 1)[1].lower()
    kind = None
    for sig, exts in magic:
        if raw.startswith(sig):
            kind = exts
            break
    rel = os.path.relpath(p, ROOT)
    if kind is None:
        warn("cannot identify the format of %s" % rel)
        continue
    if ext not in kind:
        bad("%s is %s data with a .%s extension" % (rel, kind[0], ext))
    else:
        img_count += 1
ok("%d images, format matches the extension" % img_count)

# ------------------------------------------------------------- 2. links
print("\n=== 2. markdown links ===")
link_re = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
checked = broken = 0
for md in md_files():
    base = os.path.dirname(md)
    rel = os.path.relpath(md, ROOT)
    text = open(md, encoding="utf-8", errors="replace").read()
    text = re.sub(r"```.*?```", "", text, flags=re.S)
    text = re.sub(r"`[^`\n]*`", "", text)          # inline code, not links
    for target in link_re.findall(text):
        target = target.strip()
        if target.startswith(("http://", "https://", "mailto:", "#")):
            continue
        target = target.split("#")[0]
        if not target:
            continue
        checked += 1
        if not os.path.exists(os.path.normpath(os.path.join(base, target))):
            broken += 1
            bad("%s -> %s (missing)" % (rel, target))
if not broken:
    ok("%d relative links in %d markdown files all resolve" % (checked, len(md_files())))

# ------------------------------------------------------------- 3. tables
print("\n=== 3. markdown tables ===")
tables = problems = 0
for md in md_files():
    rel = os.path.relpath(md, ROOT)
    lines = open(md, encoding="utf-8", errors="replace").read().splitlines()
    i = 0
    while i < len(lines):
        s = lines[i].strip()
        if s.startswith("|") and s.endswith("|"):
            block = []
            start = i
            while i < len(lines) and lines[i].strip().startswith("|"):
                block.append(lines[i].strip())
                i += 1
            if len(block) < 2 or not re.match(r"^\|[\s:|-]+\|$", block[1]):
                problems += 1
                bad("%s: the table at line %d has no separator row" % (rel, start + 1))
                continue
            tables += 1
            ncol = block[0].count("|")
            for k, row in enumerate(block):
                cells = len(re.findall(r"(?<!\\)\|", row)) - 1
                if cells != ncol - 1:
                    problems += 1
                    bad("%s: table row %d has %d cells, the header has %d"
                        % (rel, k + 1, cells, ncol - 1))
        else:
            i += 1
if not problems:
    ok("%d tables are well formed" % tables)

# ------------------------------------------------- 4. the screenshot index
print("\n=== 4. screenshot index ===")
shots = os.path.join(ROOT, "docs", "screenshots")
if os.path.isdir(shots):
    idx_path = os.path.join(shots, "README.md")
    imgs = sorted(f for f in os.listdir(shots) if f.lower().endswith((".png", ".jpg", ".jpeg")))
    refs = []
    if os.path.exists(idx_path):
        idx = open(idx_path, encoding="utf-8").read()
        refs = sorted(set(re.findall(r"(\d\d-\d\d-\d\d)(?:-[a-z0-9-]+)?\.(?:png|jpg|jpeg)", idx)))
        missing = [r for r in refs if not any(
            f.startswith(r) and f.lower().endswith(e)
            for f in imgs for e in (".png", ".jpg", ".jpeg"))]
        if missing:
            bad("the index references %d screenshots that do not exist: %s" % (len(missing), missing))
        else:
            ok("the index references %d screenshots, all present" % len(refs))
        orphan = [f for f in imgs if not any(f.startswith(r) for r in refs)]
        if orphan:
            warn("%d screenshots are not in the index: %s" % (len(orphan), orphan))
        else:
            ok("every screenshot is captioned")
else:
    bad("docs/screenshots/ is missing")

# ------------------------------------------------------------ 5. scripts
print("\n=== 5. shell scripts ===")
sh = walk((".sh",))
bom, crlf, syntax = [], [], []
for p in sh:
    raw = open(p, "rb").read()
    rel = os.path.relpath(p, ROOT)
    if raw.startswith(b"\xef\xbb\xbf"):
        bom.append(rel)
    if b"\r\n" in raw:
        crlf.append(rel)
    if os.path.exists(BASH):
        r = subprocess.run([BASH, "-n", p], capture_output=True, text=True)
        if r.returncode != 0:
            syntax.append(rel)
if bom:
    bad("BOM in: %s" % bom)
else:
    ok("%d shell scripts, no BOM" % len(sh))
if crlf:
    bad("CRLF in: %s" % crlf)
else:
    ok("%d shell scripts, LF line endings" % len(sh))
if syntax:
    bad("syntax errors in: %s" % syntax)
else:
    ok("every shell script passes bash -n")

# ------------------------------------------------------------ 6. python
print("\n=== 6. python helpers ===")
py = walk((".py",))
pybad = []
for p in py:
    # compile in memory - py_compile would litter the clone with __pycache__
    r = subprocess.run([sys.executable, "-c",
                        "import sys;src=open(sys.argv[1],'rb').read();compile(src,sys.argv[1],'exec')",
                        p], capture_output=True, text=True)
    if r.returncode != 0:
        pybad.append(os.path.relpath(p, ROOT))
if pybad:
    bad("compile errors in: %s" % pybad)
else:
    ok("%d python files compile" % len(py))

# ------------------------------------------------------------ 7. hygiene
print("\n=== 7. required files ===")
for r in ("README.md", "AGENTS.md", "PROJECT-HISTORY.md", "START-HERE.md",
          "SHA256SUMS.txt", ".gitattributes", ".gitignore",
          "docs/screenshots/README.md", "06-tools/verify-all.py",
          "06-tools/mcode-install-wlan.sh", "06-tools/session-2026-12-06/README.md"):
    if os.path.exists(os.path.join(ROOT, r)):
        ok("present: %s" % r)
    else:
        bad("missing: %s" % r)

print("\n" + "=" * 70)
print("FAILURES: %d   WARNINGS: %d" % (len(fails), len(warns)))
for f in fails:
    print("  FAILED: " + f)
for w in warns:
    print("  WARN  : " + w)
sys.exit(1 if fails else 0)
