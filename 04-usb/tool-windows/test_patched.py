"""Verify the PATCHED tool against the REAL upstream behaviour.

Runs the patched base.py + usbdump.py through:
  1. real usbdump.exe output (this machine)
  2. plug/unplug cycles -> does the port stay marked?
  3. the two-run usb.json round trip -> are all ports selected?
  4. twin identically-named controllers -> does history stay separated?
  5. differing port counts -> does merging crash?

Run with:  python test_patched.py
"""
import copy
import json
import os
import sys

PATCHED = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\Windows-patched"
sys.path.insert(0, PATCHED)
os.environ.setdefault("TERM_PROGRAM", "vscode")

from base import BaseUSBMap  # noqa: E402

REAL = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\probe_usbdump.json"
JSON_PATH = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\probe_patched_usb.json"

failures = []


def check(label, cond, detail=""):
    status = "PASS" if cond else "FAIL"
    print(f"  [{status}] {label}" + (f"  ({detail})" if detail else ""))
    if not cond:
        failures.append(label)


# ---------------------------------------------------------------- helpers
def port(idx, dev=None, hub=""):
    st = "DeviceConnected" if dev else "NoDeviceConnected"
    p = {
        "index": idx, "comment": None, "class": 2, "status": st,
        "type": None, "guessed": 0, "name": f"Port {idx}",
        "companion_info": {"port": 0, "hub": hub, "multiple_companions": False},
        "type_c": False, "user_connectable": True,
        "devices": [], "ever_populated": False,
    }
    if dev:
        p["devices"] = [{"name": dev, "instance_id": f"i-{dev}",
                          "speed": "USB 2.0", "devices": []}]
        p["ever_populated"] = True
    return p


def ctrl(hub, nports, pci, bdf):
    return {"name": "AMD USB 3.10 eXtensible Host Controller", "class": 0x30,
            "hub_name": hub, "port_count": nports,
            "identifiers": {"instance_id": hub + "-i", "pci_id": pci,
                            "pci_revision": 0, "bdf": bdf},
            "ports": [port(i) for i in range(1, nports + 1)]}


def twin(devs_a=None, devs_b=None):
    """Two identically-named AMD controllers: 12 ports and 8 ports."""
    devs_a = devs_a or {}
    devs_b = devs_b or {}
    a = ctrl("HUB-A", 12, ["1022", "15e0", "0", "0"], [0, 0, 0])
    b = ctrl("HUB-B", 8, ["1022", "15e0", "0", "0"], [0, 0, 2])
    for p in a["ports"]:
        if p["index"] in devs_a:
            p["devices"] = [{"name": devs_a[p["index"]], "instance_id": "i",
                             "speed": "USB 2.0", "devices": []}]
            p["ever_populated"] = True
    for p in b["ports"]:
        if p["index"] in devs_b:
            p["devices"] = [{"name": devs_b[p["index"]], "instance_id": "i",
                             "speed": "USB 2.0", "devices": []}]
            p["ever_populated"] = True
    return [a, b]


class Tool:
    def __init__(self, load=False):
        self.controllers = None
        self.controllers_historical = None
        self.json_path = JSON_PATH
        if load and os.path.exists(JSON_PATH):
            self.controllers_historical = json.load(open(JSON_PATH, "r"))

    def discover(self, cur):
        if not self.controllers_historical:
            self.controllers = cur
            self.controllers_historical = copy.deepcopy(cur)
        else:
            self.controllers = cur
            BaseUSBMap.merge_controllers(self.controllers_historical, self.controllers)

    def dump(self):
        if self.controllers_historical:
            json.dump(self.controllers_historical, open(self.json_path, "w"),
                      indent=4, sort_keys=True)

    def get_companion_port(self, port_):
        return None

    def select(self):
        sel = []
        for c in self.controllers_historical:
            for p in c["ports"]:
                if not p.get("selected"):
                    p["selected"] = BaseUSBMap.port_is_populated(self, p)
                if p["selected"]:
                    sel.append((c["hub_name"], p["index"]))
        return sel


print("=" * 72)
print("TEST 1: port stays marked after the device is unplugged")
print("=" * 72)
t = Tool()
t.discover(twin({3: "USB Stick"}, {2: "USB Stick"}))
t.discover(twin())  # everything unplugged
hist = {(c["hub_name"], p["index"]): p for c in t.controllers_historical for p in c["ports"]}
check("HUB-A port 3 still marked discovered",
      hist[("HUB-A", 3)].get("ever_populated") is True)
check("HUB-B port 2 still marked discovered",
      hist[("HUB-B", 2)].get("ever_populated") is True)
check("untouched port 5 not marked",
      hist[("HUB-A", 5)].get("ever_populated") is False)

print()
print("=" * 72)
print("TEST 2: second port on the same controller is also remembered")
print("=" * 72)
t.discover(twin({7: "USB Stick"}, {4: "USB Stick"}))
t.discover(twin())
hist = {(c["hub_name"], p["index"]): p for c in t.controllers_historical for p in c["ports"]}
for h, i in (("HUB-A", 3), ("HUB-A", 7), ("HUB-B", 2), ("HUB-B", 4)):
    check(f"{h} port {i} remembered", hist[(h, i)].get("ever_populated") is True)

print()
print("=" * 72)
print("TEST 3: all remembered ports end up selected for the map")
print("=" * 72)
sel = t.select()
check("4 ports selected", len(sel) == 4, f"selected={sorted(sel)}")

print()
print("=" * 72)
print("TEST 4: two-run usb.json round trip keeps everything")
print("=" * 72)
t.dump()
t2 = Tool(load=True)
t2.discover(twin({9: "USB Stick"}, {}))
t2.discover(twin())
t2.dump()
sel2 = t2.select()
expected = {("HUB-A", 3), ("HUB-A", 7), ("HUB-A", 9), ("HUB-B", 2), ("HUB-B", 4)}
check("5 ports selected across both runs", len(sel2) == 5, f"selected={sorted(sel2)}")
check("no port lost", set(sel2) == expected, f"got={sorted(sel2)}")

print()
print("=" * 72)
print("TEST 5: stale 'selected' key from a previous run does not drop ports")
print("=" * 72)
stale = {"index": 3, "comment": None, "class": 2, "status": "NoDeviceConnected",
         "type": None, "guessed": 0, "name": "Port 3", "devices": [],
         "ever_populated": True, "selected": False,
         "companion_info": {"port": 0, "hub": "", "multiple_companions": False}}
t3 = Tool()
t3.controllers_historical = [{"name": "X", "hub_name": "H", "class": 0x30,
                              "identifiers": {"instance_id": "x", "bdf": [0, 0, 0]},
                              "ports": [stale]}]
sel3 = t3.select()
check("stale selected=False port is re-selected because it was populated",
      len(sel3) == 1, f"selected={sel3}")

print()
print("=" * 72)
print("TEST 6: twin identically-named controllers keep separate histories")
print("=" * 72)
t4 = Tool()
t4.discover(twin({3: "A-STICK"}, {2: "B-STICK"}))
t4.discover(twin())
hist = {(c["hub_name"], p["index"]): p for c in t4.controllers_historical for p in c["ports"]}
check("HUB-A port 3 marked", hist[("HUB-A", 3)].get("ever_populated") is True)
check("HUB-B port 2 marked", hist[("HUB-B", 2)].get("ever_populated") is True)
check("HUB-A port 2 NOT marked (no cross-contamination)",
      not hist[("HUB-A", 2)].get("ever_populated"))
check("HUB-B port 3 NOT marked (no cross-contamination)",
      not hist[("HUB-B", 3)].get("ever_populated"))

print()
print("=" * 72)
print("TEST 7: merging different port counts does not crash")
print("=" * 72)
try:
    big = ctrl("HUB-A", 12, ["1022", "15e0", "0", "0"], [0, 0, 0])
    small = ctrl("HUB-B", 8, ["1022", "15e0", "0", "0"], [0, 0, 2])
    small["ports"][2]["devices"] = [{"name": "STICK", "instance_id": "i",
                                     "speed": "USB 2.0", "devices": []}]
    small["ports"][2]["ever_populated"] = True
    BaseUSBMap.merge_controllers([big], [small])
    check("merge across differing port counts succeeded", True)
except Exception as e:
    check("merge across differing port counts succeeded", False,
          f"{type(e).__name__}: {e}")

print()
print("=" * 72)
print("TEST 8: real usbdump.exe output still parses")
print("=" * 72)
raw = json.load(open(REAL, encoding="utf-8-sig"))


class FakeProc:
    @staticmethod
    def run(*a, **k):
        class R:
            stdout = json.dumps(raw).encode()
            stderr = b""
        return R()


import subprocess
_real_run = subprocess.run
subprocess.run = FakeProc.run
from Scripts import usbdump  # noqa: E402
try:
    ctrls = usbdump.get_controllers()
    subprocess.run = _real_run
    npop = sum(1 for c in ctrls for p in c["ports"] if p.get("ever_populated"))
    check("real dump parsed", len(ctrls) == 2, f"controllers={len(ctrls)}")
    check("populated ports flagged in real dump", npop > 0, f"flagged={npop}")
    check("every port has the flag key",
          all("ever_populated" in p for c in ctrls for p in c["ports"]))
except Exception as e:
    subprocess.run = _real_run
    check("real dump parsed", False, f"{type(e).__name__}: {e}")

if os.path.exists(JSON_PATH):
    os.remove(JSON_PATH)

print()
print("=" * 72)
if failures:
    print(f"RESULT: {len(failures)} FAILURE(S): {failures}")
    sys.exit(1)
print("RESULT: ALL CHECKS PASSED")
