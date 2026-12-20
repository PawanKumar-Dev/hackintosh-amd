"""Non-interactive USB map builder for this laptop.

Drives the kit's patched USBToolBox mapper (04-usb/tool-windows/Windows-patched)
without its menus:
  1. discover the controllers and their ports (read-only)
  2. choose the ports to keep
  3. build UTBMap.kext

Four things had to be worked around to make the tool run unattended:
  * `import wmi` builds pywin32's COM cache (minutes of CPU) - stubbed out,
    because every property lookup is replaced anyway;
  * `Windows.py` ends with a leftover `e = WindowsUSBMap()` line that runs the
    whole interactive tool at import time - the module is loaded without it;
  * `BaseUSBMap.__init__` calls `monu()`, the top-level menu loop, which spins
    forever once the menus are patched out - replaced with a no-op;
  * the property lookups do one full SELECT over every PnP entity per property
    per device - replaced with `Get-PnpDeviceProperty`, which is ~1000x faster.

Usage:
  python map-usb.py            -> discovery only, prints what the machine has
  python map-usb.py --build    -> discovery + build the kext
"""
import argparse, json, os, plistlib, re, shutil, subprocess, sys, types

TOOL = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\Windows-patched"
OUT = r"C:\Projects\hackintosh-amd\_work\thinkpad\map"
LOG = r"C:\Projects\hackintosh-amd\_work\thinkpad\discovery.txt"

ap = argparse.ArgumentParser()
ap.add_argument("--build", action="store_true", help="build UTBMap.kext as well")
ap.add_argument("--out", default=OUT, help="where to copy the finished kext")
ap.add_argument("--keep", default="", help="comma separated port numbers to keep (default: all)")
args = ap.parse_args()

_log = open(LOG, "w", encoding="utf-8")
_builtin_print = print


def print(*a, **k):   # noqa: A001
    _builtin_print(*a, **k)
    _builtin_print(*a, **k, file=_log)
    _log.flush()


def stage(msg):
    print("[stage] %s" % msg)


stage("start")
os.chdir(TOOL)
sys.path.insert(0, TOOL)

from Scripts import shared, utils   # noqa: E402
stage("shared+utils imported")

try:
    import termcolor2  # noqa: F401
except ImportError:
    print("termcolor2 is not installed - run: pip install termcolor2")
    sys.exit(2)

# never block on a menu
utils.TUIMenu.select = lambda self, *a, **k: None
utils.TUIMenu.start = lambda self, *a, **k: None
utils.TUIMenu.print_options = lambda self, *a, **k: None
utils.TUIOnlyPrint.start = lambda self, *a, **k: None

from base import BaseUSBMap          # noqa: E402
stage("base imported")

# 1. stub pywin32's wmi (its import builds a COM cache and burns CPU for minutes)
_stub = types.ModuleType("wmi")


class _WMI:
    def query(self, *a, **k):
        return []


_stub.WMI = _WMI
sys.modules["wmi"] = _stub

# 2. load Windows.py without its trailing "e = WindowsUSBMap()" line
_src = open(os.path.join(TOOL, "Windows.py"), encoding="utf-8").read()
_src = re.sub(r"^e\s*=\s*WindowsUSBMap\(\)\s*$", "", _src, flags=re.M)
_ns = {"__name__": "usbmaps_win", "__file__": os.path.join(TOOL, "Windows.py")}
exec(compile(_src, "Windows.py", "exec"), _ns)
win = types.SimpleNamespace(WindowsUSBMap=_ns["WindowsUSBMap"])
stage("Windows loaded")

# 3. the constructor's top-level menu loop
BaseUSBMap.monu = lambda self: None

KEYS = ["DEVPKEY_Device_BiosDeviceName", "DEVPKEY_Device_Driver",
        "DEVPKEY_Device_LocationPaths", "DEVPKEY_Device_FriendlyName",
        "DEVPKEY_Device_LocationInfo", "DEVPKEY_Device_BusReportedDeviceDesc",
        "DEVPKEY_Device_BusRelations", "DEVPKEY_PciDevice_ProgIf",
        "DEVPKEY_Device_Service"]

_PS = """
$ErrorActionPreference='SilentlyContinue'
$id = '%s'
$out = @{}
foreach ($k in @(%s)) {
  $p = Get-PnpDeviceProperty -InstanceId $id -KeyName $k
  if ($p -and $null -ne $p.Data -and $p.Data -ne '') {
    $v = $p.Data
    if ($v -is [array]) { $v = @($v | ForEach-Object { [string]$_ }) } else { $v = [string]$v }
    $out[$k] = $v
  }
}
$out | ConvertTo-Json -Depth 6 -Compress
"""
_cache = {}


def fast_properties(instance_id):
    """The properties of one device, via Get-PnpDeviceProperty (cached)."""
    if instance_id in _cache:
        return _cache[instance_id]
    script = _PS % (instance_id.replace("'", "''"), ",".join("'%s'" % k for k in KEYS))
    try:
        r = subprocess.run(["powershell", "-NoProfile", "-Command", script],
                           capture_output=True, text=True, timeout=120)
        data = json.loads(r.stdout.strip()) if r.stdout.strip() else {}
    except Exception:
        data = {}
    if not isinstance(data, dict):
        data = {}
    # the WMI path returns real ints (the mapper matches on them, e.g. the
    # controller's PCI programming interface); the fast path returns strings
    for k, v in list(data.items()):
        if isinstance(v, str) and v.strip().lstrip("-").isdigit():
            data[k] = int(v.strip())
    _cache[instance_id] = data
    return data


# 4. the property lookups and the cosmetic device names
win.WindowsUSBMap.get_property_from_wmi = lambda self, iid, prop: (
    fast_properties(iid).get(prop.value))
win.WindowsUSBMap.get_name_from_wmi = lambda self, device: None
stage("patches applied")

print("administrator:", shared.is_admin())
print()

stage("discovering")
m = win.WindowsUSBMap()
m.get_controllers()
stage("discovered")

if m.controllers_historical:
    BaseUSBMap.merge_controllers(m.controllers_historical, m.controllers)
    controllers = m.controllers_historical
else:
    controllers = m.controllers

print("=== controllers ===")
for c in controllers:
    print("%s | %s | %d ports | acpi=%s | bdf=%s | pci=%s" % (
        c["name"], c.get("class"), len(c["ports"]),
        c["identifiers"].get("acpi_path"), c["identifiers"].get("bdf"),
        c["identifiers"].get("pci_id")))

print()
print("=== ports ===")
idx = 0
for c in controllers:
    for p in c["ports"]:
        idx += 1
        comp = p.get("companion_info") or {}
        devs = [d.get("name") for d in p["devices"] if isinstance(d, dict) and d.get("name")]
        print("%3d. %-14s index=%-3s %-10s type=%-22s guessed=%-22s companion=%s/%s devs=%s" % (
            idx, p["name"], p["index"], p["class"], p["type"], p["guessed"],
            comp.get("hub"), comp.get("port"), devs or "-"))

if not args.build:
    print("\n(discovery only - run with --build to write the kext)")
    sys.exit(0)

# ---------------------------------------------------------------- selection
keep = set(int(x) for x in args.keep.split(",") if x.strip().isdigit())
idx = 0
for c in controllers:
    for p in c["ports"]:
        idx += 1
        p["selection_index"] = idx
        p["selected"] = (idx in keep) if keep else True

if not keep:
    for c in controllers:
        if len(c["ports"]) > 15:
            order = sorted(c["ports"], key=lambda p: (0 if p["devices"] else 1, p["index"]))
            keepset = {p["index"] for p in order[:15]}
            for p in c["ports"]:
                p["selected"] = p["index"] in keepset
            print("NOTE: %s has %d ports - only 15 are mapped (populated ones first)" %
                  (c["name"], len(c["ports"])))

m.controllers_historical = controllers

print("\n=== selection ===")
for c in controllers:
    sel = [p["selection_index"] for p in c["ports"] if p["selected"]]
    print("%s -> %d ports: %s" % (c["name"], len(sel), sel))

m.build_kext()

src = os.path.join(TOOL, "UTBMap.kext")
if not os.path.exists(src):
    print("the kext was not produced")
    sys.exit(3)

os.makedirs(args.out, exist_ok=True)
dst = os.path.join(args.out, "UTBMap.kext")
if os.path.exists(dst):
    shutil.rmtree(dst)
shutil.copytree(src, dst)
print("UTBMap.kext written to", dst)

info = plistlib.load(open(os.path.join(dst, "Contents", "Info.plist"), "rb"))
for name, pers in info.get("IOKitPersonalities", {}).items():
    mp = pers.get("IOProviderMergeProperties", {})
    print("  personality %-22s %2d ports, count=%s, match=%s" % (
        name, len(mp.get("ports", {})), mp.get("port-count"),
        {k: v for k, v in pers.items()
         if k.startswith("IO") and k != "IOProviderMergeProperties"}))
    for pn, pv in sorted(mp.get("ports", {}).items()):
        print("      %-8s port=%s type=%s" % (pn, pv.get("port").hex(), pv.get("UsbConnector")))
