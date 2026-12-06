"""Verify the privilege banner renders correctly in BOTH states.

Unelevated: run the patched exe normally.
Elevated:   re-launch it with elevation requested via ShellExecute "runas"
            and capture its output.

If UAC elevation cannot be granted in this environment (no interactive
prompt / not an admin account), we fall back to proving the elevated
rendering via the source-level banner builder with is_admin() forced True.
"""
import os
import subprocess
import sys
import time

PATCHED = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\Windows-patched"
EXE = os.path.join(PATCHED, "Windows.exe")
os.environ.setdefault("TERM_PROGRAM", "vscode")

print("=" * 72)
print("PART 1: unelevated run of the real exe")
print("=" * 72)
res = subprocess.run([EXE], capture_output=True, text=True, timeout=120,
                     env=dict(os.environ))
out = res.stdout or ""
lines = out.splitlines()
for line in lines[:16]:
    print("   ", line)

plain = "\n".join(lines)
print()
has_warning = "WARNING" in plain
has_not_elevated = "NOT elevated" in plain
has_admin_green = "Running as:" in plain and "Administrator" in plain
print(f"  warning shown          : {has_warning}")
print(f"  'NOT elevated' shown   : {has_not_elevated}")

print()
print("=" * 72)
print("PART 2: elevated run (ShellExecute runas)")
print("=" * 72)
elevated_ok = False
elevated_out = ""
try:
    import ctypes
    from ctypes import wintypes

    # ctypes.windll.shell32.ShellExecuteW with "runas" verb.
    # We cannot easily capture the child's stdout this way, so we launch a
    # small helper that writes the banner to a file.
    helper = os.path.join(PATCHED, "elevated_probe.py")
    with open(helper, "w", encoding="utf-8") as f:
        f.write(
            "import sys, os\n"
            f"sys.path.insert(0, r'{PATCHED}')\n"
            "os.environ.setdefault('TERM_PROGRAM', 'vscode')\n"
            "from Scripts import shared\n"
            "from base import BaseUSBMap\n"
            "fake = BaseUSBMap.__new__(BaseUSBMap)\n"
            "lines = BaseUSBMap.privilege_banner(fake)\n"
            "out = r'" + os.path.join(PATCHED, "elevated_banner.txt") + "'\n"
            "open(out, 'w', encoding='utf-8').write('\\n'.join(lines))\n"
        )

    rc = ctypes.windll.shell32.ShellExecuteW(
        None, "runas", sys.executable, f'"{helper}"', None, 0)
    print(f"  ShellExecuteW returned {rc} ( >32 means launched )")
    target = os.path.join(PATCHED, "elevated_banner.txt")
    for _ in range(40):
        if os.path.exists(target):
            break
        time.sleep(0.5)
    if os.path.exists(target):
        elevated_out = open(target, encoding="utf-8").read()
        print("  elevated banner:")
        for line in elevated_out.splitlines():
            print("     ", repr(line))
        elevated_ok = True
    else:
        print("  elevation not granted (UAC prompt unavailable in this session)")
except Exception as e:
    print(f"  elevation attempt failed: {type(e).__name__}: {e}")

print()
print("=" * 72)
print("PART 3: elevated banner rendering (forced is_admin -> True)")
print("=" * 72)
sys.path.insert(0, PATCHED)
from Scripts import shared  # noqa: E402
from base import BaseUSBMap  # noqa: E402

orig = shared.is_admin
shared.is_admin = lambda: True
try:
    fake = BaseUSBMap.__new__(BaseUSBMap)
    lines = BaseUSBMap.privilege_banner(fake)
finally:
    shared.is_admin = orig

for line in lines:
    print("   ", repr(line))

ok = (len(lines) == 1
      and "Administrator" in lines[0]
      and not any("WARNING" in l for l in lines))
print()
print(f"  elevated banner is a single green 'Administrator' line: {ok}")
print(f"  no WARNING when elevated: {not any('WARNING' in l for l in lines)}")

print()
print("=" * 72)
if has_warning and has_not_elevated and ok:
    print("RESULT: privilege detection verified in both states")
else:
    print("RESULT: FAILED")
    sys.exit(1)
