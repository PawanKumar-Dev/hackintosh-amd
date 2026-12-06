#!/usr/bin/env python3
"""
test_finish_efi.py -- tests for 06-tools/finish-efi.py

Builds real EFI fixtures from OpenCore's own Sample.plist (which uses the
plist-ARRAY format for ACPI->Add / Kernel->Add / Kernel->Block in 1.0.8) and
the real kext archives in the kit, then runs finish-efi.py against them and
checks what it reports and what it changes.

Run:  python test_finish_efi.py
"""

import plistlib
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

KIT = Path(__file__).resolve().parent.parent
TOOL = KIT / "06-tools" / "finish-efi.py"
SAMPLE = KIT / "01-bootloader" / "OpenCore-1.0.8-RELEASE" / "Docs" / "Sample.plist"

GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"

KEXT_ZIPS = {
    "Lilu.kext": "02-kexts/Lilu-1.7.2-RELEASE.zip",
    "WhateverGreen.kext": "02-kexts/WhateverGreen-1.7.1-RELEASE.zip",
    "VirtualSMC.kext": "02-kexts/VirtualSMC-1.3.8-RELEASE.zip",
    "AMFIPass.kext": "02-kexts/AMFIPass-v1.4.1-RELEASE.zip",
}

FAILURES = []
PASSES = [0]


def check(name, condition, detail=""):
    if condition:
        PASSES[0] += 1
        print("  ok   %s" % name)
    else:
        FAILURES.append("%s %s" % (name, detail))
        print("  FAIL %s %s" % (name, detail))


def extract_kext(zip_rel, dest):
    """Copy the *.kext bundle out of an archive, whatever its internal layout."""
    with zipfile.ZipFile(KIT / zip_rel) as z:
        for name in z.namelist():
            if name.endswith("/"):
                continue
            parts = name.split("/")
            idx = next((i for i, p in enumerate(parts) if p.endswith(".kext")), None)
            if idx is None:
                continue
            bundle = parts[idx]
            target = dest / bundle / "/".join(parts[idx + 1:])
            target.parent.mkdir(parents=True, exist_ok=True)
            with z.open(name) as src, open(str(target), "wb") as dst:
                shutil.copyfileobj(src, dst)


def kext_entry(bundle, exe, comment=""):
    return {
        "Arch": "x86_64",
        "BundlePath": bundle,
        "Comment": comment,
        "Enabled": True,
        "ExecutablePath": exe,
        "MaxKernel": "",
        "MinKernel": "",
        "PlistPath": "Contents/Info.plist",
    }


def make_config(good=True):
    cfg = plistlib.loads(SAMPLE.read_bytes())

    if good:
        cfg["ACPI"]["Add"] = [{
            "Comment": "EC + USBX for AMD",
            "Enabled": True,
            "Path": "SSDT-EC-USBX.aml",
        }]
        cfg["Kernel"]["Add"] = [
            kext_entry("Lilu.kext", "Contents/MacOS/Lilu"),
            kext_entry("WhateverGreen.kext", "Contents/MacOS/WhateverGreen"),
            kext_entry("VirtualSMC.kext", "Contents/MacOS/VirtualSMC"),
            kext_entry("AMFIPass.kext", "Contents/MacOS/AMFIPass"),
            kext_entry("USBToolBox.kext", "Contents/MacOS/USBToolBox"),
            kext_entry("UTBMap.kext", ""),
        ]
        cfg["Kernel"]["Block"] = [{
            "Arch": "x86_64", "Comment": "", "Enabled": True,
            "Identifier": "com.apple.iokit.IONDRVSupport",
            "MaxKernel": "", "MinKernel": "", "Strategy": "Exclude",
        }]
        cfg["Kernel"]["Emulate"]["DummyPowerManagement"] = True
        cfg["Kernel"]["Quirks"].update({
            "XhciPortLimit": False,
            "PanicNoKextDump": True,
            "PowerTimeoutKernelPanic": True,
            "ProvideCurrentCpuInfo": True,
            "DisableLinkeditJettison": True,
        })
        cfg["NVRAM"]["Add"][GUID]["boot-args"] = (
            "nvfb=1 nvaccel=1 nvfbheads=4 amfi_get_out_of_my_way=0x1 amfi=0x80 "
            "ipc_control_port_options=0 alcid=13 npci=0x3000")
        cfg["NVRAM"]["Add"][GUID]["csr-active-config"] = (0x0A43).to_bytes(4, "little")
        cfg["Misc"]["Security"]["SecureBootModel"] = "Disabled"
        cfg["PlatformInfo"]["Generic"]["SystemProductName"] = "iMacPro1,1"
        cfg["DeviceProperties"]["Add"] = {}
    else:
        # deliberately broken: what a half-finished run might leave behind
        cfg["ACPI"]["Add"] = []
        cfg["Kernel"]["Add"] = [
            kext_entry("UTBMap.kext", "Contents/MacOS/UTBMap"),
            kext_entry("UTBDefault.kext", ""),
        ]
        cfg["Kernel"]["Block"] = []
        cfg["Kernel"]["Quirks"]["XhciPortLimit"] = True
        cfg["NVRAM"]["Add"][GUID]["boot-args"] = "nv_disable=1 -v"
        cfg["NVRAM"]["Add"][GUID]["csr-active-config"] = (0x0007).to_bytes(4, "little")
        cfg["Misc"]["Security"]["SecureBootModel"] = "Default"
        cfg["DeviceProperties"]["Add"] = {
            "PciRoot(0x0,0x0,0x0,0x0)": {"layout-id": "0x0D,0x00,0x00,0x00"}
        }
    return cfg


def build_stick(root, good=True):
    oc = root / "EFI" / "OC"
    (oc / "Kexts").mkdir(parents=True, exist_ok=True)
    (oc / "ACPI").mkdir(parents=True, exist_ok=True)
    for _name, zip_rel in KEXT_ZIPS.items():
        extract_kext(zip_rel, oc / "Kexts")
    for name in ("USBToolBox.kext", "UTBMap.kext"):
        shutil.copytree(str(KIT / "04-usb" / "kexts" / name),
                        str(oc / "Kexts" / name))
    if not good:
        # the conflicting kext only belongs on a broken stick
        shutil.copytree(str(KIT / "04-usb" / "kexts" / "UTBDefault.kext"),
                        str(oc / "Kexts" / "UTBDefault.kext"))
    shutil.copy2(str(KIT / "01-bootloader" / "SSDTs" / "SSDT-EC-USBX.aml"),
                 str(oc / "ACPI" / "SSDT-EC-USBX.aml"))
    with open(str(oc / "config.plist"), "wb") as fh:
        plistlib.dump(make_config(good), fh)
    return oc


def run_tool(target, *extra):
    return subprocess.run([sys.executable, str(TOOL), str(target)] + list(extra),
                          capture_output=True, text=True, timeout=300)


def read_config(oc):
    with open(str(oc / "config.plist"), "rb") as fh:
        return plistlib.load(fh)


def by_bundle(add_list, bundle):
    for e in add_list:
        if isinstance(e, dict) and e.get("BundlePath") == bundle:
            return e
    return None


def test_good_config_passes(tmp):
    print("\nTEST 1  a fully correct config must pass with no failures")
    root = tmp / "good"
    oc = build_stick(root, good=True)
    proc = run_tool(root, "--check-only")
    check("exit code is 0", proc.returncode == 0,
          "got %d\n%s" % (proc.returncode, proc.stdout[-2500:]))
    check("no [FAIL] lines", "[FAIL]" not in proc.stdout)
    check("ocvalidate passed", "ocvalidate passed with no errors" in proc.stdout)
    check("reports the summary", "RESULT:" in proc.stdout)


def test_broken_config_gets_fixed(tmp):
    print("\nTEST 2  a broken config must be repaired by the tool")
    root = tmp / "broken"
    oc = build_stick(root, good=False)
    proc = run_tool(root)
    check("exit code is 0 after repair", proc.returncode == 0,
          "got %d\n%s" % (proc.returncode, proc.stdout[-3000:]))

    cfg = read_config(oc)
    add = cfg["Kernel"]["Add"]

    check("USBToolBox.kext added", by_bundle(add, "USBToolBox.kext") is not None)
    check("UTBDefault.kext removed from Kernel->Add",
          by_bundle(add, "UTBDefault.kext") is None)
    check("USBToolBox before UTBMap",
          [e.get("BundlePath") for e in add].index("USBToolBox.kext") <
          [e.get("BundlePath") for e in add].index("UTBMap.kext"),
          str([e.get("BundlePath") for e in add]))
    check("UTBMap ExecutablePath cleared",
          by_bundle(add, "UTBMap.kext").get("ExecutablePath") == "")
    check("ACPI->Add has SSDT-EC-USBX.aml",
          any(e.get("Path") == "SSDT-EC-USBX.aml" for e in cfg["ACPI"]["Add"]))
    check("XhciPortLimit forced false", cfg["Kernel"]["Quirks"]["XhciPortLimit"] is False)
    check("DummyPowerManagement set in Kernel->Emulate",
          cfg["Kernel"]["Emulate"].get("DummyPowerManagement") is True)
    for q in ("PanicNoKextDump", "PowerTimeoutKernelPanic", "ProvideCurrentCpuInfo"):
        check("%s forced true" % q, cfg["Kernel"]["Quirks"][q] is True)

    args = cfg["NVRAM"]["Add"][GUID]["boot-args"].split()
    for token in ("nvfb=1", "nvaccel=1", "nvfbheads=4", "amfi_get_out_of_my_way=0x1",
                  "amfi=0x80", "ipc_control_port_options=0", "alcid=13"):
        check("boot-args has %s" % token, token in args, repr(args))
    check("existing -v was kept", "-v" in args, repr(args))
    csr = cfg["NVRAM"]["Add"][GUID]["csr-active-config"]
    check("csr-active-config fixed to 0x0A43",
          int.from_bytes(csr, "little") == 0x0A43, repr(csr))
    check("csr-active-config kept as data", isinstance(csr, bytes))
    check("SecureBootModel set to Disabled",
          cfg["Misc"]["Security"]["SecureBootModel"] == "Disabled")
    check("IONDRVSupport block entry created",
          any(e.get("Identifier") == "com.apple.iokit.IONDRVSupport"
              for e in cfg["Kernel"]["Block"]))
    check("PciRoot entries removed from DeviceProperties->Add",
          cfg["DeviceProperties"]["Add"] == {})

    check("USBToolBox.kext copied to the stick",
          (oc / "Kexts" / "USBToolBox.kext" / "Contents" / "Info.plist").is_file())
    check("UTBMap.kext copied to the stick",
          (oc / "Kexts" / "UTBMap.kext" / "Contents" / "Info.plist").is_file())
    check("SSDT copied to the stick", (oc / "ACPI" / "SSDT-EC-USBX.aml").is_file())
    check("UTBDefault.kext disabled on the stick",
          not (oc / "Kexts" / "UTBDefault.kext").exists()
          and (oc / "Kexts" / "UTBDefault.kext.disabled").exists())
    check("original config.plist backed up", (oc / "config.plist.bak").is_file())

    proc2 = run_tool(root)
    check("second run still passes", proc2.returncode == 0,
          "got %d\n%s" % (proc2.returncode, proc2.stdout[-2000:]))
    cfg2 = read_config(oc)
    names = [e.get("BundlePath") for e in cfg2["Kernel"]["Add"]]
    check("no duplicate kext entries after a second run",
          names.count("USBToolBox.kext") == 1 and names.count("UTBMap.kext") == 1,
          str(names))
    check("ACPI entry not duplicated after a second run",
          len([e for e in cfg2["ACPI"]["Add"]
               if e.get("Path") == "SSDT-EC-USBX.aml"]) == 1)


def test_unfixable_problem_is_reported(tmp):
    print("\nTEST 3  a problem the tool cannot fix must be reported as FAIL")
    root = tmp / "hopeless"
    oc = build_stick(root, good=True)
    cfg = read_config(oc)
    cfg["Kernel"]["Add"] = [e for e in cfg["Kernel"]["Add"]
                            if e.get("BundlePath") != "Lilu.kext"]
    with open(str(oc / "config.plist"), "wb") as fh:
        plistlib.dump(cfg, fh)
    proc = run_tool(root, "--check-only")
    check("exit code is 1", proc.returncode == 1, "got %d" % proc.returncode)
    check("Lilu.kext reported missing", "missing Lilu.kext" in proc.stdout)
    check("says DO NOT BOOT", "DO NOT BOOT" in proc.stdout)


def test_unknown_quirk_is_rejected(tmp):
    print("\nTEST 4  a quirk that does not exist in OpenCore 1.0.8 must be caught")
    root = tmp / "badquirk"
    oc = build_stick(root, good=True)
    cfg = read_config(oc)
    cfg["Kernel"]["Quirks"]["ProvideCurrentGpuInfo"] = True
    cfg["Kernel"]["Quirks"]["DummyPowerManagement"] = True
    with open(str(oc / "config.plist"), "wb") as fh:
        plistlib.dump(cfg, fh)
    proc = run_tool(root, "--check-only")
    check("ocvalidate rejects the unknown quirks", proc.returncode == 1,
          "got %d\n%s" % (proc.returncode, proc.stdout[-1500:]))
    check("the error is reported", "ocvalidate reported errors" in proc.stdout)


def test_usage_and_missing_target(tmp):
    print("\nTEST 5  usage and error handling")
    proc = subprocess.run([sys.executable, str(TOOL)],
                          capture_output=True, text=True, timeout=60)
    check("no-args prints usage", "USAGE" in proc.stdout)
    check("no-args exits 0", proc.returncode == 0)

    proc = subprocess.run([sys.executable, str(TOOL), str(tmp / "does-not-exist")],
                          capture_output=True, text=True, timeout=60)
    check("bad target exits 2", proc.returncode == 2, "got %d" % proc.returncode)
    check("bad target explains", "Could not find" in proc.stdout)


def test_wifi_mode(tmp):
    print("\nTEST 6  --wifi installs the Realtek driver and raises csr")
    root = tmp / "wifi"
    oc = build_stick(root, good=True)
    proc = run_tool(root, "--wifi")
    check("exit code is 0", proc.returncode == 0,
          "got %d\n%s" % (proc.returncode, proc.stdout[-3000:]))

    cfg = read_config(oc)
    add = cfg["Kernel"]["Add"]
    names = [e.get("BundlePath") for e in add]

    for bundle in ("RtWlanU.kext", "RtWlanU1827.kext"):
        check("%s added to Kernel->Add" % bundle, bundle in names, str(names))
        check("%s copied to EFI/OC/Kexts" % bundle,
              (oc / "Kexts" / bundle / "Contents" / "Info.plist").is_file())

    entry = by_bundle(add, "RtWlanU.kext")
    check("RtWlanU ExecutablePath correct",
          entry and entry.get("ExecutablePath") == "Contents/MacOS/RtWlanU",
          repr(entry))
    check("RtWlanU Arch is Any", entry and entry.get("Arch") == "Any", repr(entry))

    csr = cfg["NVRAM"]["Add"][GUID]["csr-active-config"]
    val = int.from_bytes(csr, "little") if isinstance(csr, bytes) else csr
    check("csr-active-config is the union value 0x0A77", val == 0x0A77,
          hex(val))
    check("union still contains the NullMoth bits 0x0A43",
          (val & 0x0A43) == 0x0A43, hex(val))
    check("union still contains the full-disable bits 0x77",
          (val & 0x77) == 0x77, hex(val))

    check("ocvalidate passed", "ocvalidate passed with no errors" in proc.stdout)

    # the StatusBarApp utility must be on the stick root for the installer
    app = oc.parent.parent / "StatusBarApp" / "StatusBarApp.app" / "Contents" / "MacOS" / "StatusBarApp"
    check("StatusBarApp utility staged on the stick root", app.is_file(), str(app))
    check("RtWlanHelper staged on the stick root",
          (oc.parent.parent / "StatusBarApp" / "RtWlanHelper").is_file())


def test_wifi_not_applied_without_flag(tmp):
    print("\nTEST 7  without --wifi the csr value is left at 0x0A43")
    root = tmp / "nowifi"
    oc = build_stick(root, good=True)
    proc = run_tool(root)
    check("exit code is 0", proc.returncode == 0,
          "got %d\n%s" % (proc.returncode, proc.stdout[-2000:]))
    cfg = read_config(oc)
    csr = cfg["NVRAM"]["Add"][GUID]["csr-active-config"]
    val = int.from_bytes(csr, "little") if isinstance(csr, bytes) else csr
    check("csr-active-config unchanged at 0x0A43", val == 0x0A43, hex(val))
    names = [e.get("BundlePath") for e in cfg["Kernel"]["Add"]]
    check("no WiFi kext added", "RtWlanU.kext" not in names, str(names))


def main():
    print("testing %s" % TOOL)
    tmp = Path(tempfile.mkdtemp(prefix="finish-efi-test-"))
    try:
        test_good_config_passes(tmp)
        test_broken_config_gets_fixed(tmp)
        test_unfixable_problem_is_reported(tmp)
        test_unknown_quirk_is_rejected(tmp)
        test_usage_and_missing_target(tmp)
        test_wifi_mode(tmp)
        test_wifi_not_applied_without_flag(tmp)
    finally:
        shutil.rmtree(str(tmp), ignore_errors=True)

    print("")
    print("%d checks passed, %d failed" % (PASSES[0], len(FAILURES)))
    for f in FAILURES:
        print("  FAILED: %s" % f)
    return 1 if FAILURES else 0


if __name__ == "__main__":
    sys.exit(main())
