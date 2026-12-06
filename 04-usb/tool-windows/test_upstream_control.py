"""Control run: execute the SAME scenarios against UNPATCHED upstream 0.2 code.

If the upstream run fails checks that the patched run passes, the fix is real.
"""
import copy
import json
import os
import sys

UPSTREAM = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\upstream-0.2-reference"
sys.path.insert(0, UPSTREAM)
os.environ.setdefault("TERM_PROGRAM", "vscode")

from base import BaseUSBMap  # noqa: E402

JSON_PATH = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\probe_upstream_usb.json"


def port(idx, dev=None):
    st = "DeviceConnected" if dev else "NoDeviceConnected"
    p = {"index": idx, "comment": None, "class": 2, "status": st, "type": None,
         "guessed": 0, "name": f"Port {idx}",
         "companion_info": {"port": 0, "hub": "", "multiple_companions": False},
         "type_c": False, "user_connectable": True, "devices": []}
    if dev:
        p["devices"] = [{"name": dev, "instance_id": f"i-{dev}",
                          "speed": "USB 2.0", "devices": []}]
    return p


def ctrl(hub, nports):
    return {"name": "AMD USB 3.10 eXtensible Host Controller", "class": 0x30,
            "hub_name": hub, "port_count": nports,
            "identifiers": {"instance_id": hub + "-i",
                            "pci_id": ["1022", "15e0", "0", "0"],
                            "pci_revision": 0, "bdf": [0, 0, 0]},
            "ports": [port(i) for i in range(1, nports + 1)]}


def twin(devs_a=None, devs_b=None):
    devs_a = devs_a or {}
    devs_b = devs_b or {}
    a = ctrl("HUB-A", 12)
    b = ctrl("HUB-B", 8)
    for p in a["ports"]:
        if p["index"] in devs_a:
            p["devices"] = [{"name": devs_a[p["index"]], "instance_id": "i",
                             "speed": "USB 2.0", "devices": []}]
    for p in b["ports"]:
        if p["index"] in devs_b:
            p["devices"] = [{"name": devs_b[p["index"]], "instance_id": "i",
                             "speed": "USB 2.0", "devices": []}]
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

    def get_companion_port(self, p):
        return None

    def select(self):
        """Upstream's exact default-selection logic."""
        sel = []
        for c in self.controllers_historical:
            for p in c["ports"]:
                if "selected" not in p:
                    p["selected"] = bool(p["devices"])
                if p["selected"]:
                    sel.append((c["hub_name"], p["index"]))
        return sel


print("UPSTREAM 0.2 (unpatched) control run")
print("=" * 70)

t = Tool()
t.discover(twin({3: "USB Stick"}, {2: "USB Stick"}))
t.discover(twin())
sel = t.select()
print(f"  after unplug: selected = {sorted(sel)}")
print(f"  -> upstream keeps {len(sel)} of 4 populated ports in the map "
      f"(devices list is history, but selection only sees CURRENT devices)")

print()
t.discover(twin({7: "USB Stick"}, {4: "USB Stick"}))
t.discover(twin())
sel = t.select()
print(f"  after 2nd round: selected = {sorted(sel)}")

print()
print("  -- stale 'selected' key in usb.json --")
t.dump()
t2 = Tool(load=True)
t2.discover(twin({9: "USB Stick"}, {}))
t2.discover(twin())
sel2 = t2.select()
print(f"  after reload: selected = {sorted(sel2)}")
print(f"  -> upstream lost {5 - len(sel2)} port(s) that were populated")

print()
print("  -- merging differing port counts --")
try:
    big = ctrl("HUB-A", 12)
    small = ctrl("HUB-B", 8)
    small["ports"][2]["devices"] = [{"name": "STICK", "instance_id": "i",
                                     "speed": "USB 2.0", "devices": []}]
    BaseUSBMap.merge_controllers([big], [small])
    print("  -> merge succeeded (no exception)")
except Exception as e:
    print(f"  -> EXCEPTION: {type(e).__name__}: {e}")

if os.path.exists(JSON_PATH):
    os.remove(JSON_PATH)
