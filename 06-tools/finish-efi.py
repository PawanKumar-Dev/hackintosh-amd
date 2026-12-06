#!/usr/bin/env python3
"""
finish-efi.py -- Stage the USB map + SSDT into the EFI the 1401 app built, then
verify the whole configuration before you boot.

Run this on the RYZEN PC after the 1401 app has written the USB stick.

    python finish-efi.py D:\\            (or E:\\, F:\\ -- whichever is the stick)

It does four things:

  1. STAGE   copies USBToolBox.kext + UTBMap.kext into EFI\\OC\\Kexts and
             SSDT-EC-USBX.aml into EFI\\OC\\ACPI on the stick.
  2. EDIT    adds the matching Kernel->Add / ACPI->Add entries to config.plist
             (USBToolBox before UTBMap), and enforces the settings the
             NullMoth driver and the AMD platform need. The original is backed
             up first.
  3. CHECK   runs the full checklist over config.plist.
  4. VALIDATE runs OpenCore's own ocvalidate.exe.

Everything it prints is plain ASCII so it is readable in any Windows console.

Exit code: 0 = no FAIL, 1 = at least one FAIL (do not boot yet), 2 = setup error.

Note on format: OpenCore 1.0.8 stores ACPI->Add, Kernel->Add and Kernel->Block
as plist ARRAYS (the 1401 app writes them that way too). This tool reads
whichever form the file already uses and writes it back the same way.
"""

import os
import plistlib
import shutil
import subprocess
import sys
import zipfile
from pathlib import Path

# --------------------------------------------------------------------------
# constants
# --------------------------------------------------------------------------

KIT_GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"

KEXT_SOURCES = {
    "USBToolBox.kext": "04-usb/kexts/USBToolBox.kext",
    "UTBMap.kext": "04-usb/kexts/UTBMap.kext",
}

# Realtek RTL8188EU driver (the "Wireless USB OC Big Sur Adapter" build).
# RtWlanU.kext carries an IOKit personality literally named RTL8188EU_8179,
# which is the exact USB id of the TP-Link dongle in this build.
WIFI_KEXTS = {
    "RtWlanU.kext": "05-wifi/kexts/RtWlanU.kext",
    "RtWlanU1827.kext": "05-wifi/kexts/RtWlanU1827.kext",
}
WIFI_KEXT_ENTRIES = [
    ("RtWlanU.kext", "Contents/MacOS/RtWlanU"),
    ("RtWlanU1827.kext", "Contents/MacOS/RtWlanU1827"),
]

# The Realtek StatusBarApp utility. The kext alone makes the adapter appear
# but it cannot SCAN or CONNECT without this helper, so it has to be staged
# on the stick where the macOS installer (and its Terminal) can reach it.
WIFI_UTIL_SOURCE = "05-wifi/StatusBarApp"

# core kexts the build needs; installed only if the 1401 app did not already
# put them on the stick, so nothing the app chose is ever overwritten
FALLBACK_KEXTS = [
    ("Lilu.kext", "02-kexts/Lilu-1.7.2-RELEASE.zip", "patch engine"),
    ("WhateverGreen.kext", "02-kexts/WhateverGreen-1.7.1-RELEASE.zip",
     "graphics fixes"),
    ("VirtualSMC.kext", "02-kexts/VirtualSMC-1.3.8-RELEASE.zip",
     "SMC sensors and CPU power management"),
    ("AppleALC.kext", "02-kexts/AppleALC-1.9.8-RELEASE.zip", "Realtek ALC887 audio"),
    ("AMFIPass.kext", "02-kexts/AMFIPass-v1.4.1-RELEASE.zip",
     "lets the unsigned NVIDIA driver load"),
]

# the order these kexts must load in
KEXT_ORDER = [name for name, _z, _c in FALLBACK_KEXTS] + \
             ["USBToolBox.kext"] + \
             [name for name, _e in WIFI_KEXT_ENTRIES] + \
             ["UTBMap.kext"]
SSDT_SOURCE = "01-bootloader/SSDTs/SSDT-EC-USBX.aml"
SSDT_NAME = "SSDT-EC-USBX.aml"
CONFLICT_KEXT = "UTBDefault.kext"
OCVALIDATE_REL = ("01-bootloader", "OpenCore-1.0.8-RELEASE", "Utilities",
                  "ocvalidate", "ocvalidate.exe")

# boot-args the NullMoth driver requires
# (README of nullmoth/nvidia-macos-driver)
REQUIRED_BOOTARGS = [
    ("nvfb=1", "framebuffer"),
    ("nvaccel=1", "NVAccel kernel extension"),
    ("nvfbheads=4", "display heads"),
    ("amfi_get_out_of_my_way=0x1", "AMFI bypass (lets the unsigned driver load)"),
    ("amfi=0x80", "kernel code-signing bypass"),
    ("ipc_control_port_options=0", "IPC port options"),
]
FORBIDDEN_BOOTARGS = [
    ("nv_disable=1", "hides the NVIDIA card from the kernel"),
    ("-wegnoegpu", "hides the NVIDIA card from the kernel"),
]
AUDIO_ALCID = "alcid=13"
CSR_REQUIRED = 0x0A43

# The Realtek WiFi driver wants SIP fully disabled (0x77 = the classic
# csrutil disable value) while the NVIDIA driver needs the 0x0A43 bits.
# 0x0A77 is the union of both, so neither driver is left short:
#   0x0A43 & 0x0A77 == 0x0A43   (NullMoth satisfied)
#   0x0077 & 0x0A77 == 0x0077   (full SIP disable satisfied)
CSR_WIFI = 0x0A77
CSR_FULL_DISABLE = 0x77

# Kernel -> Quirks that must be true on this board (Dortania's AMD/Zen guide)
QUIRKS_TRUE = [
    ("PanicNoKextDump", "keeps the screen usable if the kernel panics"),
    ("PowerTimeoutKernelPanic", "fixes panics around power changes with Apple drivers"),
    ("ProvideCurrentCpuInfo", "gives the kernel the right CPU frequency values for AMD"),
    ("DisableLinkeditJettison", "recommended for AMD by Dortania"),
]

RESULTS = []
STATUS_PASS, STATUS_FAIL, STATUS_WARN = "PASS", "FAIL", "WARN"


# --------------------------------------------------------------------------
# helpers
# --------------------------------------------------------------------------

def say(msg=""):
    print(msg)


def record(status, text, detail=""):
    RESULTS.append((status, text, detail))
    print("[%s] %s" % (status, text))
    if detail:
        for line in str(detail).splitlines():
            if line.strip():
                print("        %s" % line)


def locate_config(target):
    """Accept a stick root, an EFI folder, an OC folder, or a config.plist."""
    target = Path(target).expanduser()
    if target.is_file() and target.name.lower() == "config.plist":
        return target.resolve()
    for c in (target / "EFI" / "OC" / "config.plist",
              target / "OC" / "config.plist",
              target / "config.plist"):
        if c.is_file():
            return c.resolve()
    return None


def load_plist(path):
    with open(path, "rb") as fh:
        return plistlib.load(fh)


def save_plist(data, path):
    tmp = path.with_suffix(".plist.tmp")
    try:
        with open(tmp, "wb") as fh:
            plistlib.dump(data, fh, fmt=plistlib.FMT_XML, sort_keys=False)
    except TypeError:
        with open(tmp, "wb") as fh:          # python < 3.8 has no sort_keys
            plistlib.dump(data, fh, fmt=plistlib.FMT_XML)
    os.replace(str(tmp), str(path))


def get_dict(cfg, *path):
    node = cfg
    for key in path:
        if not isinstance(node, dict):
            return {}
        node = node.get(key)
        if node is None:
            return {}
    return node if isinstance(node, dict) else {}


def as_int(value, default=None):
    if isinstance(value, bool):
        return default
    if isinstance(value, int):
        return value
    if isinstance(value, (bytes, bytearray)):
        return int.from_bytes(bytes(value), "little")
    if isinstance(value, str):
        for base in (0, 10):
            try:
                return int(value, base)
            except ValueError:
                continue
    return default


# --------------------------------------------------------------------------
# entry lists -- OpenCore 1.0.8 uses plist arrays for Add/Block sections
# --------------------------------------------------------------------------

def section_entries(section):
    """Return a list of (name, entry_dict) for a section, whatever its format."""
    out = []
    if isinstance(section, list):
        for e in section:
            if isinstance(e, dict):
                out.append((None, e))
    elif isinstance(section, dict):
        for name, e in section.items():
            if isinstance(e, dict):
                out.append((name, e))
    return out


def find_in(section, match_field, match_value):
    for name, entry in section_entries(section):
        if entry.get(match_field) == match_value:
            return name, entry
    return None, None


def upsert_in(section, name, match_field, match_value, entry):
    """Insert or update an entry, keeping the section's existing format."""
    if isinstance(section, list):
        for e in section:
            if isinstance(e, dict) and e.get(match_field) == match_value:
                e.clear()
                e.update(entry)
                return "updated"
        section.append(entry)
        return "added"
    if isinstance(section, dict):
        if name in section:
            section[name].clear()
            section[name].update(entry)
            return "updated"
        section[name] = entry
        return "added"
    return "added"


def remove_in(section, match_field, match_value):
    if isinstance(section, list):
        before = len(section)
        section[:] = [e for e in section
                      if not (isinstance(e, dict) and e.get(match_field) == match_value)]
        return before - len(section)
    if isinstance(section, dict):
        removed = 0
        for k in [k for k, v in section.items()
                  if isinstance(v, dict) and v.get(match_field) == match_value]:
            del section[k]
            removed += 1
        return removed
    return 0


def move_before(section, first_field, first_value, second_field, second_value):
    """Make sure the entry matching first_value comes before second_value."""
    if not isinstance(section, list):
        return False
    ia = ib = None
    for i, e in enumerate(section):
        if not isinstance(e, dict):
            continue
        if ia is None and e.get(first_field) == first_value:
            ia = i
        if ib is None and e.get(second_field) == second_value:
            ib = i
    if ia is None or ib is None:
        return False
    if ia < ib:
        return False
    a = section.pop(ia)
    if ib > ia:
        ib -= 1
    section.insert(ib, a)
    return True


def reorder_managed(section, names):
    """Put the named kexts in the given relative order, leaving others alone."""
    if not isinstance(section, list):
        return False
    present = {}
    for e in section:
        if isinstance(e, dict) and e.get("BundlePath") in names:
            present.setdefault(e.get("BundlePath"), e)
    if not present:
        return False
    out = []
    inserted = False
    for e in section:
        bp = e.get("BundlePath") if isinstance(e, dict) else None
        if bp in present:
            if not inserted:
                out.extend(present[n] for n in names if n in present)
                inserted = True
            continue
        out.append(e)
    section[:] = out
    return True


# --------------------------------------------------------------------------
# step 1: stage the files onto the stick
# --------------------------------------------------------------------------

def stage_files(kit_root, efi_dir, want_wifi=False):
    say("")
    say("=" * 72)
    say("  STEP 1  STAGE -- copy the USB map and the SSDT onto the stick")
    say("=" * 72)

    kexts_dir = efi_dir / "Kexts"
    acpi_dir = efi_dir / "ACPI"
    kexts_dir.mkdir(parents=True, exist_ok=True)
    acpi_dir.mkdir(parents=True, exist_ok=True)

    for name, rel in sorted(KEXT_SOURCES.items()):
        src = kit_root / rel
        dst = kexts_dir / name
        if not src.is_dir():
            record(STATUS_FAIL, "kit file missing: %s" % rel, "expected at %s" % src)
            continue
        shutil.copytree(str(src), str(dst), dirs_exist_ok=True)
        ok = (dst / "Contents" / "Info.plist").is_file()
        record(STATUS_PASS if ok else STATUS_FAIL,
               "%s copied to EFI/OC/Kexts" % name,
               "" if ok else "Contents/Info.plist missing after copy")

    src = kit_root / SSDT_SOURCE
    dst = acpi_dir / SSDT_NAME
    if not src.is_file():
        record(STATUS_FAIL, "kit file missing: %s" % SSDT_SOURCE, "expected at %s" % src)
    else:
        shutil.copy2(str(src), str(dst))
        ok = dst.is_file() and dst.stat().st_size > 0
        record(STATUS_PASS if ok else STATUS_FAIL,
               "%s copied to EFI/OC/ACPI" % SSDT_NAME,
               "%d bytes" % (dst.stat().st_size if dst.is_file() else 0))

    # --- Realtek RTL8188EU WiFi driver (only with --wifi) -----------------
    if want_wifi:
        for name, rel in sorted(WIFI_KEXTS.items()):
            src = kit_root / rel
            dst = kexts_dir / name
            if not src.is_dir():
                record(STATUS_WARN, "kit file missing: %s" % rel,
                       "the WiFi driver kext is not in the kit")
                continue
            shutil.copytree(str(src), str(dst), dirs_exist_ok=True)
            ok = (dst / "Contents" / "Info.plist").is_file()
            record(STATUS_PASS if ok else STATUS_FAIL,
                   "%s copied to EFI/OC/Kexts" % name,
                   "" if ok else "Contents/Info.plist missing after copy")

        # The StatusBarApp utility, staged on the stick root so the macOS
        # installer's Terminal can launch it (see the WiFi notes).
        src = kit_root / WIFI_UTIL_SOURCE
        stick_root = efi_dir.parent.parent
        dst = stick_root / "StatusBarApp"
        if not src.is_dir():
            record(STATUS_WARN, "kit file missing: %s" % WIFI_UTIL_SOURCE,
                   "the Realtek StatusBarApp utility is not in the kit")
        else:
            shutil.copytree(str(src), str(dst), dirs_exist_ok=True)
            ok = (dst / "StatusBarApp.app" / "Contents" / "MacOS" / "StatusBarApp").is_file()
            record(STATUS_PASS if ok else STATUS_FAIL,
                   "StatusBarApp utility copied to the stick root",
                   "" if ok else "StatusBarApp binary missing after copy")

    # --- core kexts: install only what the 1401 app left out --------------
    for name, zip_rel, why in FALLBACK_KEXTS:
        dst = kexts_dir / name
        if dst.is_dir():
            continue
        archive = kit_root / zip_rel
        if not archive.is_file():
            record(STATUS_WARN, "kit file missing: %s" % zip_rel,
                   "cannot install %s (%s)" % (name, why))
            continue
        try:
            with zipfile.ZipFile(str(archive)) as z:
                for member in z.namelist():
                    if member.endswith("/"):
                        continue
                    parts = member.split("/")
                    idx = next((i for i, p in enumerate(parts)
                                if p.endswith(".kext")), None)
                    if idx is None:
                        continue
                    target = kexts_dir / parts[idx] / "/".join(parts[idx + 1:])
                    target.parent.mkdir(parents=True, exist_ok=True)
                    with z.open(member) as src_f, open(str(target), "wb") as dst_f:
                        shutil.copyfileobj(src_f, dst_f)
        except Exception as exc:                              # noqa: BLE001
            record(STATUS_WARN, "could not install %s" % name, exc)
            continue
        ok = (dst / "Contents" / "Info.plist").is_file()
        record(STATUS_PASS if ok else STATUS_WARN,
               "%s was missing and has been installed" % name, why)


# --------------------------------------------------------------------------
# step 2: edit config.plist
# --------------------------------------------------------------------------

def edit_config(cfg, efi_dir, want_wifi=False):
    say("")
    say("=" * 72)
    say("  STEP 2  EDIT -- add the entries and enforce the required settings")
    say("=" * 72)

    kernel = cfg.setdefault("Kernel", {})
    kadd = kernel.setdefault("Add", [])
    acpi = cfg.setdefault("ACPI", {})
    aadd = acpi.setdefault("Add", [])

    # --- UTBDefault.kext must not be present ------------------------------
    n = remove_in(kadd, "BundlePath", CONFLICT_KEXT)
    if n:
        record(STATUS_PASS, "removed %s from Kernel->Add" % CONFLICT_KEXT,
               "it conflicts with UTBMap.kext")
    folder = efi_dir / "Kexts" / CONFLICT_KEXT
    if folder.exists():
        renamed = folder.with_name(CONFLICT_KEXT + ".disabled")
        try:
            if renamed.exists():
                shutil.rmtree(str(renamed))
            folder.rename(renamed)
            record(STATUS_PASS, "renamed EFI/OC/Kexts/%s" % CONFLICT_KEXT,
                   "now: %s  (not loaded - you can delete it safely)" % renamed.name)
        except Exception as exc:                              # noqa: BLE001
            record(STATUS_WARN, "could not rename %s" % CONFLICT_KEXT, exc)

    # --- Misc -> Boot -> HideAuxiliary --------------------------------------
    # The macOS installer is a recovery (auxiliary) entry. OpenCore hides
    # auxiliary entries when HideAuxiliary is on, so the boot menu shows only
    # Windows and the installer looks missing. The 1401 app has a rule for
    # exactly this ("The macOS installer is hidden in the boot menu" - 552
    # uploaded configs had it on).
    boot = cfg.setdefault("Misc", {}).setdefault("Boot", {})
    if boot.get("HideAuxiliary", False) is not False:
        boot["HideAuxiliary"] = False
        record(STATUS_PASS, "Misc->Boot HideAuxiliary set to false",
               "otherwise the macOS installer entry is hidden in the boot "
               "menu and you would only see Windows")

    # --- SSDT-EC-USBX.aml -------------------------------------------------
    # On AMD the embedded controller and the USBX device both have to exist for
    # macOS to drive them. The 1401 app generates those tables FROM THIS
    # MACHINE'S OWN DSDT - on the A320M-K it produced SSDT-EC.aml (defining
    # \_SB.PCI0.SBRG.EC, the AMD southbridge) and SSDT-USBX.aml (defining
    # \_SB.USBX). OpenCore's generic SSDT-EC-USBX.aml instead puts the EC at
    # \_SB.PCI0.LPCB.EC, a path this board does not have, and it defines
    # \_SB.USBX a second time. So: only add the generic table when the config
    # has no EC and no USBX table of its own.
    def enabled_acpi_paths():
        paths = set()
        for _n, e in section_entries(aadd):
            if e.get("Enabled", True) and e.get("Path"):
                paths.add(e["Path"])
        return paths

    have = enabled_acpi_paths()
    own = {p for p in have if p.lower() != SSDT_NAME.lower()}
    have_ec = any(p.lower().startswith("ssdt-ec") for p in own)
    have_usbx = any("usbx" in p.lower() for p in own)

    if have_ec and have_usbx:
        # the app already generated board-specific EC and USBX tables
        removed = False
        for _n, e in section_entries(aadd):
            if e.get("Path") == SSDT_NAME and e.get("Enabled", True):
                e["Enabled"] = False
                removed = True
        if removed:
            record(STATUS_PASS,
                   "SSDT-EC-USBX.aml disabled - it would duplicate the app's own tables",
                   "the app's SSDT-EC.aml and SSDT-USBX.aml are generated from "
                   "this board's own DSDT, so they are more accurate than the "
                   "generic table")
        else:
            record(STATUS_PASS,
                   "no generic SSDT-EC-USBX added - the config already has its own "
                   "EC and USBX tables",
                   "the app's SSDT-EC.aml and SSDT-USBX.aml are generated from "
                   "this board's own DSDT")
    else:
        ssdt_entry = {
            "Comment": "EC + USBX device (_DSM) for AMD - required on Ryzen",
            "Enabled": True,
            "Path": SSDT_NAME,
        }
        action = upsert_in(aadd, SSDT_NAME, "Path", SSDT_NAME, ssdt_entry)
        record(STATUS_PASS, "ACPI->Add entry %s for %s" % (action, SSDT_NAME),
               "set Enabled = true")

    # --- USBToolBox.kext --------------------------------------------------
    usbtoolbox = {
        "Arch": "x86_64",
        "BundlePath": "USBToolBox.kext",
        "Comment": "USB port map support - must load BEFORE UTBMap.kext",
        "Enabled": True,
        "ExecutablePath": "Contents/MacOS/USBToolBox",
        "MaxKernel": "",
        "MinKernel": "",
        "PlistPath": "Contents/Info.plist",
    }
    action = upsert_in(kadd, "USBToolBox.kext", "BundlePath",
                       "USBToolBox.kext", usbtoolbox)
    record(STATUS_PASS, "Kernel->Add entry %s for USBToolBox.kext" % action,
           "Enabled = true")

    # --- UTBMap.kext ------------------------------------------------------
    utbmap = {
        "Arch": "x86_64",
        "BundlePath": "UTBMap.kext",
        "Comment": "Generated USB port map (plist only, no binary)",
        "Enabled": True,
        "ExecutablePath": "",
        "MaxKernel": "",
        "MinKernel": "",
        "PlistPath": "Contents/Info.plist",
    }
    action = upsert_in(kadd, "UTBMap.kext", "BundlePath", "UTBMap.kext", utbmap)
    record(STATUS_PASS, "Kernel->Add entry %s for UTBMap.kext" % action,
           "Enabled = true, ExecutablePath = empty")

    # --- Realtek RTL8188EU WiFi driver -------------------------------------
    if want_wifi:
        for bundle, exe in WIFI_KEXT_ENTRIES:
            upsert_in(kadd, bundle, "BundlePath", bundle, {
                "Arch": "Any",
                "BundlePath": bundle,
                "Comment": "Realtek RTL8188EU WiFi driver",
                "Enabled": True,
                "ExecutablePath": exe,
                "MaxKernel": "",
                "MinKernel": "",
                "PlistPath": "Contents/Info.plist",
            })
            record(STATUS_PASS, "Kernel->Add entry created for %s" % bundle,
                   "ExecutablePath = %s" % exe)

    # --- order: USBToolBox must come before UTBMap -----------------------
    if move_before(kadd, "BundlePath", "USBToolBox.kext",
                   "BundlePath", "UTBMap.kext"):
        record(STATUS_PASS, "order fixed: USBToolBox.kext now loads before UTBMap.kext")
    else:
        record(STATUS_PASS, "order is correct: USBToolBox.kext loads before UTBMap.kext")

    # --- core kexts that are on the stick but missing from Kernel->Add ----
    kexts_dir = efi_dir / "Kexts"
    for name, _zip_rel, why in FALLBACK_KEXTS:
        if not (kexts_dir / name).is_dir():
            continue
        if find_in(kadd, "BundlePath", name)[1] is not None:
            continue
        upsert_in(kadd, name, "BundlePath", name, {
            "Arch": "x86_64",
            "BundlePath": name,
            "Comment": why,
            "Enabled": True,
            "ExecutablePath": "Contents/MacOS/%s" % name[:-len(".kext")],
            "MaxKernel": "",
            "MinKernel": "",
            "PlistPath": "Contents/Info.plist",
        })
        record(STATUS_PASS, "Kernel->Add entry created for %s" % name, why)

    # --- final load order --------------------------------------------------
    if reorder_managed(kadd, KEXT_ORDER):
        record(STATUS_PASS, "load order set",
               "Lilu first, then its plugins, then USBToolBox, then UTBMap")

    # --- Kernel -> Emulate -> DummyPowerManagement (AMD) -------------------
    emulate = kernel.setdefault("Emulate", {})
    if emulate.get("DummyPowerManagement", None) is not True:
        emulate["DummyPowerManagement"] = True
        record(STATUS_PASS, "Kernel->Emulate DummyPowerManagement set to true",
               "AMD has no native power management - Dortania requires this")

    # --- Kernel -> Quirks ---------------------------------------------------
    quirks = kernel.setdefault("Quirks", {})
    if quirks.get("XhciPortLimit", False) is not False:
        quirks["XhciPortLimit"] = False
        record(STATUS_PASS, "Kernel->Quirks XhciPortLimit set to false",
               "USBToolBox handles the port limit itself, and the patch is broken on 11.3+")
    for name, why in QUIRKS_TRUE:
        if quirks.get(name, None) is not True:
            quirks[name] = True
            record(STATUS_PASS, "Kernel->Quirks %s set to true" % name, why)

    # --- NVRAM: boot-args + csr-active-config ------------------------------
    nvram = cfg.setdefault("NVRAM", {}).setdefault("Add", {})
    guid = nvram.setdefault(KIT_GUID, {})

    boot_args = guid.get("boot-args", "")
    if not isinstance(boot_args, str):
        boot_args = ""
    tokens = boot_args.split()
    added = []
    for token, _why in REQUIRED_BOOTARGS:
        if token not in tokens:
            tokens.append(token)
            added.append(token)
    if AUDIO_ALCID not in tokens:
        tokens.append(AUDIO_ALCID)
        added.append(AUDIO_ALCID)
    removed = []
    for token, why in FORBIDDEN_BOOTARGS:
        while token in tokens:
            tokens.remove(token)
            removed.append("%s (%s)" % (token, why))
    if added or removed:
        guid["boot-args"] = " ".join(tokens)
        if added:
            record(STATUS_PASS, "boot-args updated", "added: %s" % " ".join(added))
        if removed:
            record(STATUS_PASS, "boot-args cleaned",
                   "removed: %s" % "; ".join(removed))
    else:
        record(STATUS_PASS, "boot-args already has every required flag")

    existing_csr = guid.get("csr-active-config")
    csr = as_int(existing_csr, None)
    target_csr = CSR_WIFI if want_wifi else CSR_REQUIRED
    if csr is None:
        guid["csr-active-config"] = target_csr.to_bytes(4, "little")
        record(STATUS_PASS, "csr-active-config set to 0x%X" % target_csr,
               "the NullMoth driver requires the 0x%X bits" % CSR_REQUIRED)
    elif (csr & target_csr) != target_csr:
        if isinstance(existing_csr, (bytes, bytearray)):
            guid["csr-active-config"] = target_csr.to_bytes(4, "little")
        else:
            guid["csr-active-config"] = target_csr
        record(STATUS_PASS, "csr-active-config updated",
               "0x%X -> 0x%X (the NullMoth driver requires the 0x%X bits)" %
               (csr, target_csr, CSR_REQUIRED))
    else:
        record(STATUS_PASS, "csr-active-config already correct (0x%X)" % csr)
    if want_wifi:
        record(STATUS_PASS,
               "csr-active-config carries the union value 0x%X" % CSR_WIFI,
               "0x%X (NullMoth) | 0x%X (SIP fully disabled, for the WiFi driver) "
               "= 0x%X -- both drivers are satisfied" %
               (CSR_REQUIRED, CSR_FULL_DISABLE, CSR_WIFI))

    # --- SecureBootModel ----------------------------------------------------
    security = cfg.setdefault("Misc", {}).setdefault("Security", {})
    if security.get("SecureBootModel", "") != "Disabled":
        security["SecureBootModel"] = "Disabled"
        record(STATUS_PASS, "Misc->Security SecureBootModel set to Disabled",
               "required for the unsigned NVIDIA driver to load")

    # --- Kernel->Block --------------------------------------------------------
    ident = "com.apple.iokit.IONDRVSupport"
    block_entry = {
        "Arch": "x86_64",
        "Comment": "Do not load IONDRVSupport (needed by the NVIDIA driver)",
        "Enabled": True,
        "Identifier": ident,
        "MaxKernel": "",
        "MinKernel": "",
        "Strategy": "Exclude",
    }
    _name, existing = find_in(kernel.get("Block", []), "Identifier", ident)
    if existing is None:
        block = kernel.setdefault("Block", [])
        upsert_in(block, ident, "Identifier", ident, block_entry)
        record(STATUS_PASS, "Kernel->Block entry created for %s" % ident,
               "Strategy = Exclude")
    else:
        changed = []
        if existing.get("Strategy") != "Exclude":
            existing["Strategy"] = "Exclude"
            changed.append("Strategy")
        if not existing.get("Enabled", True):
            existing["Enabled"] = True
            changed.append("Enabled")
        record(STATUS_PASS, "Kernel->Block entry for IONDRVSupport is present",
               "fixed: %s" % ", ".join(changed) if changed else "already correct")

    # --- DeviceProperties: no PciRoot entries on AMD ------------------------
    dp = cfg.setdefault("DeviceProperties", {}).setdefault("Add", {})
    pciroot = [k for k in dp if isinstance(k, str) and k.startswith("PciRoot")]
    if pciroot:
        for key in pciroot:
            dp.pop(key, None)
        record(STATUS_PASS, "removed %d PciRoot entr%s from DeviceProperties->Add" %
               (len(pciroot), "y" if len(pciroot) == 1 else "ies"),
               "the AMD audio layout-id belongs in boot-args (%s), not here" % AUDIO_ALCID)


# --------------------------------------------------------------------------
# step 3: verify
# --------------------------------------------------------------------------

def check_config(cfg, efi_dir, want_wifi=False):
    say("")
    say("=" * 72)
    say("  STEP 3  CHECK -- verifying config.plist")
    say("=" * 72)

    kernel = get_dict(cfg, "Kernel")
    kadd = kernel.get("Add", [])
    acpi = get_dict(cfg, "ACPI")
    aadd = acpi.get("Add", [])

    # ---- kexts present and in the right order ---------------------------
    for bundle, note in (("USBToolBox.kext", "must load BEFORE UTBMap.kext"),
                         ("UTBMap.kext", "your generated port map")):
        _name, entry = find_in(kadd, "BundlePath", bundle)
        if entry is None:
            record(STATUS_FAIL, "Kernel->Add is missing %s" % bundle, note)
        elif not entry.get("Enabled", True):
            record(STATUS_FAIL, "%s is present but Disabled" % bundle, note)
        else:
            record(STATUS_PASS, "Kernel->Add has %s enabled" % bundle, note)

    order = [e.get("BundlePath") for _n, e in section_entries(kadd)]
    if "USBToolBox.kext" in order and "UTBMap.kext" in order:
        if order.index("USBToolBox.kext") < order.index("UTBMap.kext"):
            record(STATUS_PASS, "USBToolBox.kext loads before UTBMap.kext")
        else:
            record(STATUS_FAIL, "UTBMap.kext loads BEFORE USBToolBox.kext",
                   "USBToolBox must come earlier in Kernel->Add or the map is ignored")

    _n, utbmap = find_in(kadd, "BundlePath", "UTBMap.kext")
    if utbmap is not None:
        exe = utbmap.get("ExecutablePath", "")
        if exe == "" or exe is None:
            record(STATUS_PASS,
                   "UTBMap.kext ExecutablePath is empty (correct - it has no binary)")
        else:
            record(STATUS_FAIL, "UTBMap.kext ExecutablePath is not empty",
                   "set it to:  (blank)")

    _n, conflict = find_in(kadd, "BundlePath", CONFLICT_KEXT)
    if conflict is not None:
        record(STATUS_FAIL, "%s is in Kernel->Add" % CONFLICT_KEXT,
               "remove it - %s and UTBMap.kext conflict" % CONFLICT_KEXT)
    else:
        record(STATUS_PASS, "%s is not in Kernel->Add (correct)" % CONFLICT_KEXT)

    for bundle in ("Lilu.kext", "AMFIPass.kext"):
        _name, entry = find_in(kadd, "BundlePath", bundle)
        if entry is None:
            record(STATUS_FAIL, "Kernel->Add is missing %s" % bundle,
                   "NullMoth needs both Lilu.kext and AMFIPass.kext")
        elif not entry.get("Enabled", True):
            record(STATUS_FAIL, "%s is present but Disabled" % bundle)
        else:
            record(STATUS_PASS, "Kernel->Add has %s enabled" % bundle)

    # ---- files actually on the stick -------------------------------------
    kexts_dir = efi_dir / "Kexts"
    for _name, entry in section_entries(kadd):
        bundle = entry.get("BundlePath")
        if not bundle:
            continue
        if not (kexts_dir / bundle).is_dir():
            record(STATUS_FAIL, "kext file missing on the stick: %s" % bundle,
                   "expected EFI\\OC\\Kexts\\%s" % bundle)

    if (kexts_dir / CONFLICT_KEXT).exists():
        record(STATUS_FAIL, "EFI\\OC\\Kexts contains %s" % CONFLICT_KEXT,
               "it conflicts with UTBMap.kext - delete that folder")

    # ---- SSDT ------------------------------------------------------------
    # The EC and the USBX device must exist. Either the app's own generated
    # tables (SSDT-EC.aml + SSDT-USBX.aml) or OpenCore's generic
    # SSDT-EC-USBX.aml - but never both, because the generic table defines
    # \_SB.USBX a second time and puts the EC at a path AMD boards lack.
    acpi_paths = {}
    for _n, e in section_entries(aadd):
        if e.get("Path"):
            acpi_paths[e["Path"]] = bool(e.get("Enabled", True))
    own_ec = [p for p, on in acpi_paths.items()
              if on and p.lower().startswith("ssdt-ec")
              and p.lower() != SSDT_NAME.lower()]
    own_usbx = [p for p, on in acpi_paths.items()
                if on and "usbx" in p.lower()
                and p.lower() != SSDT_NAME.lower()]
    generic_on = acpi_paths.get(SSDT_NAME, False)

    if own_ec and own_usbx and generic_on:
        record(STATUS_FAIL, "%s is ALSO enabled - it duplicates them" % SSDT_NAME,
               "the generic table defines \\_SB.USBX a second time and puts the EC "
               "at \\_SB.PCI0.LPCB.EC, which this board lacks - disable it")
    elif (own_ec and own_usbx) or generic_on:
        if own_ec and own_usbx:
            record(STATUS_PASS, "ACPI has its own EC and USBX tables",
                   "%s, %s - generated from this board's own DSDT" %
                   (own_ec[0], own_usbx[0]))
        else:
            record(STATUS_PASS, "ACPI->Add has %s enabled" % SSDT_NAME)
    else:
        record(STATUS_FAIL, "no EC/USBX table is enabled",
               "you need %s, or the app's own SSDT-EC.aml + SSDT-USBX.aml" % SSDT_NAME)
    if generic_on and not (efi_dir / "ACPI" / SSDT_NAME).is_file():
        record(STATUS_FAIL, "ACPI file missing on the stick: %s" % SSDT_NAME,
               "expected EFI\\OC\\ACPI\\%s" % SSDT_NAME)

    # ---- Kernel -> Emulate -------------------------------------------------
    emulate = get_dict(cfg, "Kernel", "Emulate")
    if emulate.get("DummyPowerManagement", None) is True:
        record(STATUS_PASS, "Kernel->Emulate DummyPowerManagement = true",
               "AMD has no native power management")
    else:
        record(STATUS_FAIL, "Kernel->Emulate DummyPowerManagement is not true",
               "Dortania: 'required for all AMD CPU based systems'")

    # ---- Kernel -> Quirks ---------------------------------------------------
    quirks = get_dict(cfg, "Kernel", "Quirks")

    def quirk_bool(name, default=None):
        val = quirks.get(name, default)
        return val if isinstance(val, bool) else default

    if quirk_bool("XhciPortLimit", False) is False:
        record(STATUS_PASS,
               "Kernel->Quirks XhciPortLimit = false (correct with USBToolBox)")
    else:
        record(STATUS_FAIL, "Kernel->Quirks XhciPortLimit is not false",
               "it must be false - the patch is broken on macOS 11.3+")

    for quirk, why in QUIRKS_TRUE:
        val = quirk_bool(quirk, None)
        if val is True:
            record(STATUS_PASS, "Kernel->Quirks %s = true" % quirk, why)
        elif val is False:
            record(STATUS_FAIL, "Kernel->Quirks %s = false" % quirk, why)
        else:
            record(STATUS_FAIL, "Kernel->Quirks %s is not set" % quirk, why)

    for quirk in ("DisableIoMapper", "DisableIoMapperMapping"):
        if quirk_bool(quirk, False) is True:
            record(STATUS_WARN, "Kernel->Quirks %s = true" % quirk,
                   "not needed on AMD (no VT-d / DMAR) - harmless, but Dortania says NO")

    # ---- NVRAM: boot-args ------------------------------------------------
    nvram = get_dict(cfg, "NVRAM", "Add")
    guid = nvram.get(KIT_GUID, {})
    boot_args = guid.get("boot-args", "")
    if not isinstance(boot_args, str):
        boot_args = ""
    tokens = boot_args.split()

    for token, why in REQUIRED_BOOTARGS:
        if token in tokens:
            record(STATUS_PASS, "boot-args has %s" % token, why)
        else:
            record(STATUS_FAIL, "boot-args is missing %s" % token, why)

    for token, why in FORBIDDEN_BOOTARGS:
        if token in tokens:
            record(STATUS_FAIL, "boot-args contains %s" % token, why)

    if AUDIO_ALCID in tokens:
        record(STATUS_PASS, "boot-args has %s (ALC887 audio layout)" % AUDIO_ALCID)
    else:
        record(STATUS_WARN, "boot-args has no %s" % AUDIO_ALCID,
               "your board's Realtek ALC887 needs %s in boot-args" % AUDIO_ALCID)

    npci = [t for t in tokens if t.startswith("npci=")]
    if npci:
        record(STATUS_PASS, "boot-args has %s" % npci[0],
               "the substitute for Above 4G Decoding (your board has no such option)")
    else:
        record(STATUS_WARN, "boot-args has no npci= value yet",
               "expected - your A320M-K has no Above 4G Decoding option. The 1401 app "
               "adds npci=0x2000 / npci=0x3000 by itself if the boot stops at "
               "'[PCI configuration begin]'")

    # ---- csr-active-config ----------------------------------------------
    target_csr = CSR_WIFI if want_wifi else CSR_REQUIRED
    csr = as_int(guid.get("csr-active-config"), None)
    if csr is None:
        record(STATUS_FAIL, "csr-active-config is missing from NVRAM->Add")
    elif (csr & target_csr) != target_csr:
        record(STATUS_FAIL, "csr-active-config = 0x%X" % csr,
               "it must include the 0x%X bits%s" %
               (target_csr,
                " (NullMoth 0x%X OR full-disable 0x%X)" %
                (CSR_REQUIRED, CSR_FULL_DISABLE) if want_wifi else ""))
    else:
        record(STATUS_PASS, "csr-active-config = 0x%X (correct)" % csr)

    # ---- Realtek WiFi driver ---------------------------------------------
    if want_wifi:
        for bundle, _exe in WIFI_KEXT_ENTRIES:
            _n, entry = find_in(kadd, "BundlePath", bundle)
            if entry is None:
                record(STATUS_FAIL, "Kernel->Add is missing %s" % bundle,
                       "the Realtek RTL8188EU driver needs it")
            elif not entry.get("Enabled", True):
                record(STATUS_FAIL, "%s is present but Disabled" % bundle)
            else:
                record(STATUS_PASS, "Kernel->Add has %s enabled" % bundle)
            if not (kexts_dir / bundle).is_dir():
                record(STATUS_FAIL, "WiFi kext missing on the stick: %s" % bundle,
                       "expected EFI\\OC\\Kexts\\%s" % bundle)

    # ---- SecureBootModel -------------------------------------------------
    sbm = get_dict(cfg, "Misc", "Security").get("SecureBootModel", "")
    if sbm == "Disabled":
        record(STATUS_PASS, "Misc->Security SecureBootModel = Disabled (correct)")
    else:
        record(STATUS_FAIL, "Misc->Security SecureBootModel is '%s'" % sbm,
               "it must be 'Disabled' for the unsigned NVIDIA driver to load")

    # ---- Kernel->Block ----------------------------------------------------
    _n, block = find_in(kernel.get("Block", []), "Identifier",
                            "com.apple.iokit.IONDRVSupport")
    if block is None:
        record(STATUS_FAIL, "Kernel->Block is missing com.apple.iokit.IONDRVSupport",
               "add it with Strategy = Exclude")
    elif block.get("Strategy") != "Exclude" or not block.get("Enabled", True):
        record(STATUS_FAIL, "Kernel->Block entry for IONDRVSupport is wrong",
               "Strategy must be 'Exclude' and Enabled true")
    else:
        record(STATUS_PASS, "Kernel->Block excludes com.apple.iokit.IONDRVSupport")

    # ---- DeviceProperties -------------------------------------------------
    dp = get_dict(cfg, "DeviceProperties", "Add")
    pciroot = [k for k in dp if isinstance(k, str) and k.startswith("PciRoot")]
    if pciroot:
        record(STATUS_WARN, "DeviceProperties->Add contains PciRoot entries",
               "delete them - the AMD audio layout-id belongs in boot-args (%s), "
               "not in DeviceProperties" % AUDIO_ALCID)
    else:
        record(STATUS_PASS,
               "DeviceProperties->Add has no PciRoot entries (correct for AMD)")

    # ---- Misc -> Boot: HideAuxiliary ---------------------------------------
    boot = get_dict(cfg, "Misc", "Boot")
    if boot.get("HideAuxiliary", False) is False:
        record(STATUS_PASS, "Misc->Boot HideAuxiliary = false",
               "the macOS installer entry will show in the boot menu")
    else:
        record(STATUS_WARN, "Misc->Boot HideAuxiliary is true",
               "the macOS installer is a recovery entry and would be HIDDEN - "
               "the boot menu would show only Windows. Hold Space at the "
               "picker to reveal it, or set this to false")

    # ---- SMBIOS ------------------------------------------------------------
    generic = get_dict(cfg, "PlatformInfo", "Generic")
    model = generic.get("SystemProductName", "")
    # Both are dGPU-only Macs with no iGPU requirement, which is what an AMD
    # box with a discrete NVIDIA card needs. The 1401 app picks MacPro7,1.
    if model in ("MacPro7,1", "iMacPro1,1"):
        record(STATUS_PASS, "PlatformInfo SystemProductName = %s" % model,
               "a dGPU-only Mac model with no iGPU requirement - correct "
               "for an AMD box with a discrete card")
    elif model:
        record(STATUS_WARN, "PlatformInfo SystemProductName = '%s'" % model,
               "MacPro7,1 or iMacPro1,1 is what the 1401 app uses - a Mac "
               "model that supports a discrete GPU without an iGPU")
    else:
        record(STATUS_WARN, "PlatformInfo SystemProductName is empty")


# --------------------------------------------------------------------------
# ocvalidate
# --------------------------------------------------------------------------

def run_ocvalidate(kit_root, config_path):
    say("")
    say("=" * 72)
    say("  STEP 4  OCVALIDATE -- OpenCore's own config validator")
    say("=" * 72)

    candidates = [kit_root.joinpath(*OCVALIDATE_REL)]
    candidates.append(kit_root.joinpath(*OCVALIDATE_REL[:-1], "ocvalidate"))
    exe = None
    for c in candidates:
        if c.is_file():
            exe = c
            break
    if exe is None:
        record(STATUS_WARN, "ocvalidate not found",
               "looked for %s" % " and ".join(str(c) for c in candidates))
        return
    try:
        if os.name != "nt":
            os.chmod(str(exe), 0o755)
        proc = subprocess.run([str(exe), str(config_path)],
                              capture_output=True, text=True, timeout=120)
    except Exception as exc:                                  # noqa: BLE001
        record(STATUS_WARN, "could not run ocvalidate", exc)
        return

    out = ((proc.stdout or "") + (proc.stderr or "")).replace("\r", "")
    for line in out.splitlines():
        if line.strip():
            print("        %s" % line)

    if proc.returncode == 0:
        record(STATUS_PASS, "ocvalidate passed with no errors")
    else:
        record(STATUS_FAIL,
               "ocvalidate reported errors (exit code %d)" % proc.returncode,
               "fix every line above before booting")


# --------------------------------------------------------------------------
# main
# --------------------------------------------------------------------------

def main(argv):
    script = Path(argv[0]) if argv else Path(sys.argv[0])
    kit_root = script.resolve().parent.parent

    args = list(argv[1:])
    check_only = "--check-only" in args
    want_wifi = "--wifi" in args
    args = [a for a in args if not a.startswith("--")]

    if not args:
        say("")
        say("  finish-efi.py -- stage and verify the USB stick EFI")
        say("")
        say("  USAGE:  python finish-efi.py <USB stick root> [--wifi]")
        say("")
        say("          <USB stick root> is the drive that contains the EFI folder,")
        say("          for example D:\\   (the letter of your USB stick)")
        say("")
        say("  OPTIONS:")
        say("    --wifi         also install the Realtek RTL8188EU WiFi driver and")
        say("                   raise csr-active-config to 0x0A77 so the WiFi")
        say("                   driver and the NVIDIA driver both work")
        say("    --check-only   verify only, change nothing")
        say("")
        say("  The kit folder is detected automatically next to this script.")
        say("  It also runs on macOS (python3 finish-efi.py /Volumes/ESP/EFI/OC)")
        say("")
        return 0

    target = args[0]
    config_path = locate_config(target)
    if config_path is None:
        say("")
        say("  Could not find EFI\\OC\\config.plist under: %s" % target)
        say("")
        say("  Point me at the USB stick's ROOT (the drive letter that contains")
        say("  the EFI folder), or at the config.plist itself.")
        say("")
        return 2

    efi_dir = config_path.parent
    say("")
    say("=" * 72)
    say("  finish-efi  --  kit: %s" % kit_root)
    say("  config:      %s" % config_path)
    say("=" * 72)

    cfg = load_plist(config_path)

    if not check_only:
        stage_files(kit_root, efi_dir, want_wifi=want_wifi)

        backup = config_path.with_suffix(".plist.bak")
        try:
            shutil.copy2(str(config_path), str(backup))
            say("")
            say("  Original config.plist backed up to %s" % backup.name)
        except Exception as exc:                              # noqa: BLE001
            record(STATUS_WARN, "could not back up config.plist", exc)

        edit_config(cfg, efi_dir, want_wifi=want_wifi)
        try:
            save_plist(cfg, config_path)
            record(STATUS_PASS, "config.plist written")
        except Exception as exc:                              # noqa: BLE001
            record(STATUS_FAIL, "could not write config.plist", exc)
            return 1

    check_config(cfg, efi_dir, want_wifi=want_wifi)
    run_ocvalidate(kit_root, config_path)

    fails = [r for r in RESULTS if r[0] == STATUS_FAIL]
    warns = [r for r in RESULTS if r[0] == STATUS_WARN]
    passes = [r for r in RESULTS if r[0] == STATUS_PASS]

    say("")
    say("=" * 72)
    say("  RESULT:  %d passed,  %d failed,  %d warnings" %
        (len(passes), len(fails), len(warns)))
    say("=" * 72)
    if fails:
        say("")
        say("  DO NOT BOOT YET. Fix these first:")
        for _s, text, detail in fails:
            say("    - %s" % text)
            if detail:
                say("        %s" % detail)
        say("")
        say("  Your original config.plist is saved as config.plist.bak next to it.")
        return 1

    say("")
    say("  All checks passed. You can boot from the stick.")
    if warns:
        say("")
        say("  Review the warnings above - they are usually fine on this board.")
    say("")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
