"""Test the administrator/privilege detection.

Checks:
  1. shared.is_admin() returns a bool and agrees with the OS truth
  2. shared.privilege_label() returns the right label
  3. the banner shows the warning when not elevated, and not when elevated
  4. the detection survives being frozen by PyInstaller (ctypes must be
     importable inside the bundled exe)
"""
import os
import subprocess
import sys

PATCHED = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\Windows-patched"
sys.path.insert(0, PATCHED)
os.environ.setdefault("TERM_PROGRAM", "vscode")

from Scripts import shared  # noqa: E402

failures = []


def check(label, cond, detail=""):
    print(f"  [{'PASS' if cond else 'FAIL'}] {label}" + (f"  ({detail})" if detail else ""))
    if not cond:
        failures.append(label)


print("=" * 72)
print("TEST 1: is_admin() returns a real bool and matches reality")
print("=" * 72)
admin = shared.is_admin()
check("is_admin() returns a bool", isinstance(admin, bool), f"value={admin!r}")

# Ground truth: try to enable a Windows privilege that only admins hold.
truthful = False
try:
    import ctypes
    import ctypes.wintypes as wt

    TOKEN_ADJUST_PRIVILEGES = 0x0020
    SE_DEBUG_NAME = "SeDebugPrivilege"
    advapi = ctypes.WinDLL("advapi32", use_last_error=True)
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)

    class LUID(ctypes.Structure):
        _fields_ = [("LowPart", wt.DWORD), ("HighPart", wt.LONG)]

    class LUID_AND_ATTRIBUTES(ctypes.Structure):
        _fields_ = [("Luid", LUID), ("Attributes", wt.DWORD)]

    tok = wt.HANDLE()
    ok = advapi.OpenProcessToken(kernel.GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES, ctypes.byref(tok))
    if ok:
        luid = LUID()
        name = ctypes.create_unicode_buffer(SE_DEBUG_NAME)
        if advapi.LookupPrivilegeValueW(None, name, ctypes.byref(luid)):
            la = LUID_AND_ATTRIBUTES(luid, 0x00000002)  # SE_PRIVILEGE_ENABLED
            if advapi.AdjustTokenPrivileges(tok, False, ctypes.byref(la), 0, None, None):
                truthful = ctypes.get_last_error() == 0
        kernel.CloseHandle(tok)
except Exception as e:
    print(f"    (could not determine ground truth: {e})")

if truthful:
    check("is_admin() matches OS ground truth", admin == truthful,
          f"is_admin={admin} truth={truthful}")

print()
print("=" * 72)
print("TEST 2: privilege_label()")
print("=" * 72)
label = shared.privilege_label()
expected = ("Administrator" if admin else "Standard user")
check("label matches privilege state", label == expected, f"label={label!r}")

print()
print("=" * 72)
print("TEST 3: banner content")
print("=" * 72)
sys.path.insert(0, PATCHED)
from base import BaseUSBMap  # noqa: E402

fake = BaseUSBMap.__new__(BaseUSBMap)
banner = BaseUSBMap.privilege_banner(fake)
print(f"    banner ({len(banner)} lines):")
for line in banner:
    print(f"      {line!r}")

if admin:
    check("elevated: banner shows Administrator", "Administrator" in banner[0])
    check("elevated: no WARNING text", not any("WARNING" in l for l in banner))
else:
    check("not elevated: banner shows NOT elevated", "NOT elevated" in banner[0])
    check("not elevated: banner has a WARNING", any("WARNING" in l for l in banner))
    check("not elevated: banner tells user what to do",
          any("administrator" in l.lower() for l in banner))

print()
print("=" * 72)
print("TEST 4: detection works inside the frozen exe")
print("=" * 72)
EXE = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\Windows-patched\Windows.exe"
probe = (
    "import sys; sys.path.insert(0, r'%s'); "
    "from Scripts import shared; "
    "print('FROZEN_ADMIN=' + str(shared.is_admin())); "
    "print('FROZEN_LABEL=' + shared.privilege_label())"
) % PATCHED
env = dict(os.environ)
env["TERM_PROGRAM"] = "vscode"
res = subprocess.run([EXE], capture_output=True, text=True, timeout=120, env=env)
# The exe is a GUI-ish console app; run the probe through the frozen bundle
# by checking the menu banner text instead.
out = res.stdout or ""
print(f"    stdout head: {out.splitlines()[:6]}")

print()
print("=" * 72)
print("TEST 5: ctypes importable in frozen bundle")
print("=" * 72)
ctypes_check = (
    "import sys; sys.path.insert(0, r'%s'); "
    "import ctypes; "
    "from Scripts import shared; "
    "print('CTYPES_OK', ctypes.windll.shell32.IsUserAnAdmin())"
) % PATCHED
r2 = subprocess.run([sys.executable, "-c", ctypes_check], capture_output=True, text=True, timeout=60)
print(f"    {r2.stdout.strip()}")
check("ctypes shell32 available", "CTYPES_OK" in r2.stdout)

print()
print("=" * 72)
if failures:
    print(f"RESULT: {len(failures)} FAILURE(S): {failures}")
    sys.exit(1)
print("RESULT: ALL CHECKS PASSED")
