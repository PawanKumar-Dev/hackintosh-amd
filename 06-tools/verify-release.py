"""Verify the published v1.0.0 release: metadata, the source archives, and
that the archives contain exactly the tagged tree."""
import hashlib, json, os, shutil, stat, subprocess, sys, tarfile, tempfile, urllib.request, zipfile

REPO = "PawanKumar-Dev/hackintosh-amd"
TAG = "v1.0.0"
HERE = os.path.dirname(os.path.abspath(__file__))
# the clone to check: an explicit path, or the repository this script lives in
CLONE = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.dirname(HERE)
# work in a temp directory - never inside the clone that is being inspected
WORK = tempfile.mkdtemp(prefix="mcode-release-")
fails = []


def ok(m): print("  PASS  " + m)
def bad(m): fails.append(m); print("  FAIL  " + m)


cred = subprocess.run(["git", "credential", "fill"],
                      input="protocol=https\nhost=github.com\n\n",
                      capture_output=True, text=True).stdout
tok = [l[9:].strip() for l in cred.splitlines() if l.startswith("password=")][0]


def api(u):
    r = urllib.request.Request(u, headers={"Authorization": "Bearer " + tok,
                                           "Accept": "application/vnd.github+json",
                                           "User-Agent": "mcode"})
    return json.load(urllib.request.urlopen(r, timeout=60))


# ---------------------------------------------------------------- metadata
print("=== 1. release metadata ===")
rel = api("https://api.github.com/repos/%s/releases/tags/%s" % (REPO, TAG))
print("  id            :", rel["id"])
print("  tag_name      :", rel["tag_name"])
print("  name          :", rel["name"])
print("  draft         :", rel["draft"])
print("  prerelease    :", rel["prerelease"])
print("  published_at  :", rel["published_at"])
print("  html_url      :", rel["html_url"])
print("  body length   :", len(rel.get("body") or ""))
if rel["draft"]:
    bad("the release is still a draft")
else:
    ok("published (not a draft)")
if rel["prerelease"]:
    bad("the release is flagged as a pre-release")
else:
    ok("final release, not a pre-release")
if rel["tag_name"] != TAG:
    bad("tag_name is %s, expected %s" % (rel["tag_name"], TAG))
else:
    ok("tag_name matches")
if not (rel.get("body") or "").strip():
    bad("the release has no notes")
else:
    ok("release notes present (%d characters)" % len(rel["body"]))
latest = api("https://api.github.com/repos/%s/releases/latest" % REPO)
if latest["tag_name"] == TAG:
    ok("this is the repository's latest release")
else:
    bad("latest release is %s, not %s" % (latest["tag_name"], TAG))

# ---------------------------------------------------------------- assets
print("\n=== 2. release assets ===")
assets = rel.get("assets") or []
for a in assets:
    print("  asset         :", a["name"], a["size"], "bytes")
if not assets:
    print("  (no uploaded assets - GitHub generates the source archives)")

shutil.rmtree(WORK, ignore_errors=True)
os.makedirs(WORK, exist_ok=True)

archives = {
    "zip": "https://github.com/%s/archive/refs/tags/%s.zip" % (REPO, TAG),
    "tar.gz": "https://github.com/%s/archive/refs/tags/%s.tar.gz" % (REPO, TAG),
}
for kind, url in archives.items():
    path = os.path.join(WORK, "v1.0.0." + kind.replace("/", "."))
    r = urllib.request.Request(url, headers={"User-Agent": "mcode"})
    with urllib.request.urlopen(r, timeout=180) as resp, open(path, "wb") as f:
        shutil.copyfileobj(resp, f)
    size = os.path.getsize(path)
    digest = hashlib.sha256(open(path, "rb").read()).hexdigest()
    print("  %-6s       : %9d bytes  sha256 %s" % (kind, size, digest[:16]))

# ------------------------------------------------- archive vs tagged tree
print("\n=== 3. the archives match the tagged tree ===")
tree = subprocess.run(["git", "-C", CLONE, "ls-tree", "-r", "--name-only", TAG],
                      capture_output=True, text=True).stdout.split("\n")
tree = [t for t in tree if t.strip()]
print("  tracked files in the tag :", len(tree))

zp = os.path.join(WORK, "v1.0.0.zip")
with zipfile.ZipFile(zp) as z:
    names = z.namelist()
    prefix = names[0].split("/")[0] if names else ""
    rel_zip = sorted(n[len(prefix) + 1:] for n in names if not n.endswith("/"))
    # a spot check on content
    def member(rel):
        for n in names:
            if n[len(prefix) + 1:] == rel:
                return z.read(n)
        return None
    sha = hashlib.sha256(member("README.md")).hexdigest()
    # compare against the TAGGED tree, not the clone's tip: the tip is
    # deliberately ahead of the release
    tagged_readme = subprocess.run(["git", "-C", CLONE, "show", "%s:README.md" % TAG],
                                   capture_output=True).stdout
    z_sha = hashlib.sha256(tagged_readme).hexdigest()
    z_shot = member("docs/screenshots/README.md") is not None
    z_kext = member("06-tools/mcode-install-wlan.sh") is not None

tp = os.path.join(WORK, "v1.0.0.tar.gz")
with tarfile.open(tp) as t:
    members = [m.name for m in t.getmembers() if m.isfile()]
    prefix = members[0].split("/")[0] if members else ""
    rel_tar = sorted(m[len(prefix) + 1:] for m in members)

for label, got in (("zip", rel_zip), ("tar.gz", rel_tar)):
    missing = sorted(set(tree) - set(got))
    extra = sorted(set(got) - set(tree))
    if missing:
        bad("%s archive is missing %d tracked files: %s" % (label, len(missing), missing[:5]))
    elif extra:
        bad("%s archive has %d files that are not in the tag: %s" % (label, len(extra), extra[:5]))
    else:
        ok("%s archive contains exactly the %d tracked files of the tag" % (label, len(tree)))

if sha == z_sha:
    ok("README.md in the archive is byte-identical to the clone")
else:
    bad("README.md differs between the archive and the clone")
if z_shot:
    ok("docs/screenshots/README.md is in the archive")
else:
    bad("docs/screenshots/README.md is missing from the archive")
if z_kext:
    ok("06-tools/mcode-install-wlan.sh is in the archive")
else:
    bad("06-tools/mcode-install-wlan.sh is missing from the archive")

# --------------------------------------------- the tree's own integrity
print("\n=== 4. the checked-out tag passes the repo's own verifier ===")
r = subprocess.run([sys.executable, os.path.join(CLONE, "06-tools", "verify-clone.py"), CLONE],
                   capture_output=True, text=True)
tail = [l for l in r.stdout.splitlines() if l.startswith(("  FAIL", "  WARN", "FAILURES"))]
for l in tail:
    print("   " + l.strip())
if r.returncode == 0:
    ok("verify-clone.py passes on the tagged tree")
else:
    bad("verify-clone.py reported problems on the tagged tree")

print("\n" + "=" * 70)
print("FAILURES: %d" % len(fails))
for f in fails:
    print("  FAILED: " + f)
sys.exit(1 if fails else 0)
