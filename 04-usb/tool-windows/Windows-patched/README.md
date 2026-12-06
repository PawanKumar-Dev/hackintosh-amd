# Patched USBToolBox (Windows)

This is upstream **USBToolBox 0.2** with fixes for the "ports I already tested
keep disappearing" problem, plus an administrator check.

## What was wrong

Upstream 0.2 kept a port's history in two places that did not survive:

1. **Selection only looked at *current* devices.** `select_ports()` defaulted
   `port["selected"] = bool(port["devices"])`. `devices` is the *live* device
   list, so the moment you unplugged the stick, the port dropped out of the
   map. A port you had already proved works vanished from the result.

2. **The `selected` flag was persisted into `usb.json`.** On the next launch
   the stale `selected: false` was reused as-is, so ports populated since the
   last run were never picked up.

3. **Two identically-named controllers merged into each other.** On AMD boards
   the CPU-integrated and chipset xHCI both report
   "AMD USB 3.10 eXtensible Host Controller". Upstream matched them on
   `pci_id`/`location_paths`, which are often identical, so history from the
   12-port controller bled into the 8-port one.

4. **Ports were merged by list position, not by index.**
   `merge_devices()` did `new_controller["ports"][controller["ports"].index(port)]`,
   which attributes devices to the wrong port (or raises `IndexError`) when the
   two port lists differ in length or order.

5. **No administrator check.** The WMI property queries (ACPI path, driver
   key, location paths) return empty data without elevation, so the map
   silently loses device names and paths. Nothing told you about it.

## What changed

- New persistent `ever_populated` flag per port. Once a device has been seen in
  a port, that port stays marked as discovered forever - across unplugging and
  across restarts.
- Selection and the `P` / `D` bulk actions now use that flag, so a port you
  already tested stays in the map.
- The `selected` default is recomputed every time instead of inheriting a
  stale value from `usb.json`.
- Controllers are disambiguated by root hub name when they share a friendly
  name.
- Ports are merged by their `index` key instead of list position.
- **The tool now detects whether it is running as Administrator** and says so
  on the main menu, with a red warning telling you to right-click and choose
  "Run as administrator" if it is not. The same warning appears on the Port
  Discovery screen.

## How to use it

1. Copy this folder to the machine running Windows.
2. Right-click **Windows.exe** and choose **Run as administrator**. The menu
   confirms it with a green `Running as: Administrator` line.
3. `D` to discover. Plug a device into each port you want to keep - once, then
   move on. You do **not** need to keep anything plugged in.
4. `B` back, then `S` to select.
5. `P` enables every port you have ever populated. `K` builds **UTBMap.kext**.

Ports you have already tested are shown in **cyan** in the discovery screen
when empty, and **green** while a device is actually plugged in.

## Rebuilding

```
cd spec
pyinstaller --noconfirm --clean --distpath ../dist --workpath ../build Windows.spec
```

Requires Python 3.12 with `wmi`, `termcolor2`, `ansiescapes`
(`git+https://github.com/embedded-dev/ansiescapes.git`) and `pywin32`.

## Checksum

Windows.exe SHA256: `c4fe73cac1da27d811ca961ae28731041c20a0355d90e718cd73874ac89a264d`
