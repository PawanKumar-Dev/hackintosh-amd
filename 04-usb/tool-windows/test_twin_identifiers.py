"""Targeted test: twin controllers that are identical in EVERY identifier
except the root hub name.

This is the user's exact board: two controllers both named
"AMD USB 3.10 eXtensible Host Controller", same pci_id, same pci_revision,
same bdf (as Windows may report), differing only by root hub.

Upstream merges their histories together (ports leak between controllers).
The patched build must keep them separate.
"""
import copy
import os
import sys


def make_module(marker):
    """Import base.py from a given tree under a unique name."""
    import importlib
    for mod in list(sys.modules):
        if mod == "base" or mod.startswith("Scripts"):
            del sys.modules[mod]
    tree = marker
    sys.path.insert(0, tree)
    import base
    sys.path.remove(tree)
    return base


def scenario(base_mod):
    """Plug into A3 and B2, unplug, then plug into A7 and B4."""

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
                # IDENTICAL identifiers for both twins - only hub_name differs
                "identifiers": {"instance_id": "AMD-INST", "pci_id": ["1022", "15e0", "0", "0"],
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

    hist = None
    for devs in ({"A": {3: "STICK"}, "B": {2: "STICK"}}, {"A": {}, "B": {}},
                 {"A": {7: "STICK"}, "B": {4: "STICK"}}, {"A": {}, "B": {}}):
        cur = twin(devs["A"], devs["B"])
        if not hist:
            hist = copy.deepcopy(cur)
        else:
            base_mod.BaseUSBMap.merge_controllers(hist, cur)

    out = {}
    for c in hist:
        for p in c["ports"]:
            names = [d.get("name") for d in p["devices"] if d.get("name")]
            if names:
                out[(c["hub_name"], p["index"])] = names
    return out


UPSTREAM = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\upstream-0.2-reference"
PATCHED = r"C:\Projects\hackintosh-amd\04-usb\tool-windows\Windows-patched"

print("Twin controllers, identical identifiers, differing only by root hub name")
print("=" * 70)
print("Expected: A3, A7 (HUB-A) and B2, B4 (HUB-B) -- four separate entries")
print()

for label, tree in (("UPSTREAM 0.2", UPSTREAM), ("PATCHED", PATCHED)):
    m = make_module(tree)
    res = scenario(m)
    print(f"{label}:")
    for k in sorted(res):
        print(f"    {k[0]} port {k[1]} -> {res[k]}")
    ports = set(res.keys())
    ok = ports == {("HUB-A", 3), ("HUB-A", 7), ("HUB-B", 2), ("HUB-B", 4)}
    print(f"    -> {'PASS: 4 distinct ports, no cross-contamination' if ok else 'FAIL: ' + str(sorted(ports))}")
    print()
