"""Does a missing 'required' BIOS setting block the 1401 build, or is it advice?"""
import io
import re
import zipfile

ZIP = r"C:\Projects\hackintosh-amd\05-gpu-nvidia\1401-Windows-2.7.2.zip"

with zipfile.ZipFile(ZIP) as z:
    g = z.read("1401/engine/app/p1401/guide.py").decode("utf-8", "replace")
    lines = g.splitlines()

    print("=" * 74)
    print("How Setting.required / if_missing are rendered")
    print("=" * 74)
    for i, l in enumerate(lines):
        if re.search(r"\.required|if_missing|blocker", l):
            print(f"  {i+1:5d}: {l.strip()[:170]}")

    print()
    print("=" * 74)
    print("build_guide(): blockers that stop a build")
    print("=" * 74)
    start = next((i for i, l in enumerate(lines) if "def build_guide" in l), None)
    if start is not None:
        for j in range(start, min(len(lines), start + 95)):
            print(f"  {j+1:5d}: {lines[j].rstrip()[:170]}")
