"""Build the ThinkPad X1 Carbon Gen 9 EFI.

The configuration is written against OpenCore 1.0.8's own Sample.plist schema
(so ocvalidate is happy by construction) and filled with:
  * the platform truth from a known-good X1 Carbon Gen 9 EFI (Tiger Lake,
    Iris Xe, AX201, ALC287);
  * the proven choices from the Ryzen PC's working NullMoth config
    (09-final-configs/internal-BOOT.plist): the NVRAM policy, the security
    settings, the tool set, the -v verbose boot.
"""
import os, plistlib, random, shutil, string, subprocess, sys, uuid, zipfile

KIT = r"C:\Projects\hackintosh-amd"
WORK = r"C:\Projects\hackintosh-amd\_work\thinkpad"
OUT = r"C:\Projects\hackintosh-amd\..\hackintosh-thinkpad\EFI"
OUT = r"C:\Projects\hackintosh-amd\90-local-kit\thinkpad-efi"
SAMPLE = os.path.join(KIT, "01-bootloader", "OpenCore-1.0.8-RELEASE", "Docs", "Sample.plist")
OCZIP = os.path.join(WORK, "opencore-1.0.8-RELEASE.zip")
STAGING = os.path.join(WORK, "staging")
KIT_KEXTS = os.path.join(KIT, "02-kexts", "ready")
USB_KEXTS = os.path.join(KIT, "04-usb", "kexts")
GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
fails = []


def ok(m):
    print("  PASS  " + m)


def bad(m):
    fails.append(m)
    print("  FAIL  " + m)


def check(c, m):
    ok(m) if c else bad(m)
    return c


# ---------------------------------------------------------------- SMBIOS
ALPHABET = "ABCDEFGHJKLMNPQRSTUVWXYZ0123456789"


def gen_serial():
    return "".join(random.choice(ALPHABET) for _ in range(12))


def gen_mlb():
    return "".join(random.choice(ALPHABET) for _ in range(17))


def gen_rom():
    rom = bytearray(random.getrandbits(8) for _ in range(6))
    s = sum((b >> 4) + (b & 0xF) for b in rom[:5])
    rom[5] = (0x100 - (s & 0xFF)) & 0xFF
    return rom.hex().upper()


def write_smbios():
    serial, mlb, u = gen_serial(), gen_mlb(), str(uuid.uuid4()).upper()
    rom = gen_rom()
    d = os.path.join(OUT, "SMBIOS.txt")
    with open(d, "w", encoding="utf-8") as f:
        f.write("# SMBIOS for the ThinkPad X1 Carbon Gen 9 - KEEP THIS FILE PRIVATE\n")
        f.write("# It is an identity: never commit it, never share it.\n")
        f.write("SystemSerialNumber = %s\nMLB               = %s\nSystemUUID        = %s\nROM               = %s\n"
                % (serial, mlb, u, rom))
    print("  SMBIOS written to", d)
    return serial, mlb, u, rom


# ---------------------------------------------------------------- kexts
KEXTS = [
    # (source, name)
    (os.path.join(KIT_KEXTS, "Lilu.kext"), "Lilu.kext"),
    (os.path.join(STAGING, "WhateverXe-WhateverXe.kext", "WhateverXe.kext"), "WhateverXe.kext"),
    (os.path.join(KIT_KEXTS, "VirtualSMC.kext"), "VirtualSMC.kext"),
    (os.path.join(STAGING, "SMCBatteryManager-VirtualSMC-1.3.8-DEBUG", "Kexts", "SMCProcessor.kext"), "SMCProcessor.kext"),
    (os.path.join(STAGING, "SMCBatteryManager-VirtualSMC-1.3.8-DEBUG", "Kexts", "SMCBatteryManager.kext"), "SMCBatteryManager.kext"),
    (os.path.join(STAGING, "SMCBatteryManager-VirtualSMC-1.3.8-DEBUG", "Kexts", "SMCLightSensor.kext"), "SMCLightSensor.kext"),
    (os.path.join(STAGING, "SMCBatteryManager-VirtualSMC-1.3.8-DEBUG", "Kexts", "SMCSuperIO.kext"), "SMCSuperIO.kext"),
    (os.path.join(KIT_KEXTS, "AppleALC.kext"), "AppleALC.kext"),
    (os.path.join(KIT_KEXTS, "AMFIPass.kext"), "AMFIPass.kext"),
    (os.path.join(STAGING, "RestrictEvents-RestrictEvents-1.1.6-RELEASE", "RestrictEvents.kext"), "RestrictEvents.kext"),
    (os.path.join(KIT_KEXTS, "RealtekRTL8111.kext"), "RealtekRTL8111.kext"),
    (os.path.join(USB_KEXTS, "USBToolBox.kext"), "USBToolBox.kext"),
    (os.path.join(WORK, "map", "UTBMap.kext"), "UTBMap.kext"),
    (os.path.join(STAGING, "VoodooI2C-VoodooI2C-2.9.1-RELEASE", "VoodooI2C.kext"), "VoodooI2C.kext"),
    (os.path.join(STAGING, "VoodooI2C-VoodooI2C-2.9.1-RELEASE", "VoodooI2CHID.kext"), "VoodooI2CHID.kext"),
    (os.path.join(STAGING, "VoodooPS2-VoodooPS2Controller-2.3.7-RELEASE", "VoodooPS2Controller.kext"), "VoodooPS2Controller.kext"),
    (os.path.join(STAGING, "ECEnabler-ECEnabler-1.0.6-RELEASE", "ECEnabler.kext"), "ECEnabler.kext"),
    (os.path.join(STAGING, "itlwm-AirportItlwm_v2.3.0_stable_Sonoma14.4.kext", "AirportItlwm.kext"), "AirportItlwm.kext"),
    (os.path.join(STAGING, "IntelBluetooth-IntelBluetooth-v2.4.0", "IntelBluetoothFirmware.kext"), "IntelBluetoothFirmware.kext"),
    (os.path.join(STAGING, "IntelBluetooth-IntelBluetooth-v2.4.0", "IntelBTPatcher.kext"), "IntelBTPatcher.kext"),
    (os.path.join(STAGING, "IntelBluetooth-IntelBluetooth-v2.4.0", "IntelBluetoothInjector.kext"), "IntelBluetoothInjector.kext"),
    (os.path.join(STAGING, "BlueToolFixup-BrcmPatchRAM-2.7.2-DEBUG", "BlueToolFixup.kext"), "BlueToolFixup.kext"),
    (os.path.join(STAGING, "BrightnessKeys-BrightnessKeys-1.0.3-RELEASE", "BrightnessKeys.kext"), "BrightnessKeys.kext"),
    (os.path.join(STAGING, "NVMeFix-NVMeFix-1.1.3-RELEASE", "NVMeFix.kext"), "NVMeFix.kext"),
]

SSDT_SOURCES = [
    (os.path.join(WORK, "x1c9-SSDT-AWAC.aml"), "SSDT-AWAC.aml"),
    (os.path.join(WORK, "x1c9-SSDT-EC-USBX.aml"), "SSDT-EC-USBX.aml"),
    (os.path.join(WORK, "x1c9-SSDT-PLUG.aml"), "SSDT-PLUG.aml"),
    (os.path.join(WORK, "x1c9-SSDT-PMC.aml"), "SSDT-PMC.aml"),
    (os.path.join(WORK, "x1c9-SSDT-PNLF.aml"), "SSDT-PNLF.aml"),
    (os.path.join(WORK, "x1c9-SSDT-RHUB.aml"), "SSDT-RHUB.aml"),
    (os.path.join(WORK, "x1c9-SSDT-XOSI.aml"), "SSDT-XOSI.aml"),
]


def build_tree():
    print("=== the EFI tree ===")
    if os.path.isdir(OUT):
        shutil.rmtree(OUT, ignore_errors=True)
    ocsrc = os.path.join(KIT, "01-bootloader", "OpenCore-1.0.8-RELEASE", "X64", "EFI")
    shutil.copytree(ocsrc, OUT)
    ok("OpenCore 1.0.8 RELEASE copied")

    # the drivers the config references
    drv = os.path.join(OUT, "OC", "Drivers")
    z = zipfile.ZipFile(OCZIP)
    for n in z.namelist():
        if n.startswith("X64/EFI/OC/Drivers/") and n.endswith(".efi"):
            dst = os.path.join(drv, os.path.basename(n))
            with z.open(n) as src, open(dst, "wb") as out:
                shutil.copyfileobj(src, out)
    ok("drivers: %s" % sorted(f for f in os.listdir(drv) if f.endswith(".efi")))

    kextdir = os.path.join(OUT, "OC", "Kexts")
    for src, name in KEXTS:
        if not os.path.exists(src):
            bad("missing kext source: %s" % src)
            continue
        shutil.copytree(src, os.path.join(kextdir, name), dirs_exist_ok=True)
    ok("%d kexts in EFI/OC/Kexts" % len([x for x in os.listdir(kextdir) if x.endswith(".kext")]))

    acpidir = os.path.join(OUT, "OC", "ACPI")
    for f in os.listdir(acpidir):
        if f.endswith(".aml"):
            os.remove(os.path.join(acpidir, f))
    for src, name in SSDT_SOURCES:
        if not os.path.exists(src):
            bad("missing SSDT: %s" % src)
            continue
        shutil.copyfile(src, os.path.join(acpidir, name))
    ok("%d SSDTs in EFI/OC/ACPI" % len([f for f in os.listdir(acpidir) if f.endswith(".aml")]))


def ke(bundle, exe=True):
    # BundlePath is relative to EFI/OC, ExecutablePath relative to the bundle
    return {
        "Arch": "Any",
        "BundlePath": "Kexts/" + bundle,
        "Comment": "",
        "Enabled": True,
        "ExecutablePath": ("Contents/MacOS/" + bundle.split("/")[-1][:-5]) if exe else "",
        "MaxKernel": "",
        "MinKernel": "",
        "PlistPath": "Kexts/" + bundle + "/Contents/Info.plist",
    }


def build_config(serial, mlb, uu, rom):
    print("\n=== the configuration ===")
    c = plistlib.load(open(SAMPLE, "rb"))

    c["ACPI"]["Add"] = [
        {"Comment": n, "Enabled": True, "Path": "\\" + n} for _, n in SSDT_SOURCES
    ]
    _tpl = dict(c["ACPI"]["Patch"][0])
    _tpl.update({"Comment": "Change _OSI to XOSI", "Enabled": True,
                 "Find": b"_OSI", "Replace": b"XOSI"})
    c["ACPI"]["Patch"] = [_tpl]
    ok("ACPI: %d SSDTs + the XOSI patch" % len(c["ACPI"]["Add"]))

    q = c["Booter"]["Quirks"]
    for k, v in (("AllowRelocationBlock", False), ("AvoidRuntimeDefrag", True),
                 ("DevirtualiseMmio", True), ("DisableVariableWrite", False),
                 ("EnableSafeModeSlide", True), ("FixupAppleEfiImages", True),
                 ("ProtectUefiServices", True),
                 ("ProvideCustomSlide", True), ("RebuildAppleMemoryMap", True),
                 ("ResizeAppleGpuBars", -1), ("SetupVirtualMap", True),
                 ("SyncRuntimePermissions", True)):
        q[k] = v
    ok("Booter quirks: the coherent modern-laptop MAT set")

    kq = c["Kernel"]["Quirks"]
    for k, v in (("AppleCpuPmCfgLock", False), ("AppleXcpmCfgLock", True),
                 ("AppleXcpmExtraMsrs", True), ("CustomSMBIOSGuid", True),
                 ("DisableIoMapper", True), ("DisableIoMapperMapping", False),
                 ("DisableLinkeditJettison", True), ("DisableRtcChecksum", True),
                 ("PanicNoKextDump", True),
                 ("PowerTimeoutKernelPanic", True), ("ProvideCurrentCpuInfo", False),
                 ("SetApfsTrimTimeout", -1), ("XhciPortLimit", False)):
        kq[k] = v
    c["Kernel"]["Emulate"]["DummyPowerManagement"] = False
    c["Kernel"]["Block"] = []
    c["Kernel"]["Patch"] = []
    ok("Kernel: Intel quirks, DummyPowerManagement off, no AMD patches, no IONDRVSupport block")

    add = []
    for _, name in KEXTS:
        add.append(ke(name, exe=(name != "UTBMap.kext")))
    for plugin, parent in (("VoodooI2CServices.kext", "VoodooI2C.kext"),
                            ("VoodooGPIO.kext", "VoodooI2C.kext"),
                            ("VoodooInput.kext", "VoodooI2C.kext"),
                            ("VoodooPS2Keyboard.kext", "VoodooPS2Controller.kext"),
                            ("VoodooPS2Mouse.kext", "VoodooPS2Controller.kext"),
                            ("VoodooPS2Trackpad.kext", "VoodooPS2Controller.kext")):
        b = parent + "/Contents/PlugIns/" + plugin
        e = ke(b)
        e["Comment"] = "plug-in of " + parent
        add.append(e)
    c["Kernel"]["Add"] = add
    ok("Kernel: %d kext entries (every nested plug-in listed explicitly)" % len(add))

    c["NVRAM"]["Add"] = {
        "4D1EDE05-38C7-4A6A-9CC6-4BCCA8B38C14": {"DefaultBackgroundColor": b"\x00\x00\x00\x00"},
        "4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102": {"rtc-blacklist": b""},
        GUID: {
            "boot-args": "-v keepsyms=1 alcid=21 -allow3d -igfxdvmt -disablegfxfirmware "
                         "-vi2c-force-polling -wex-tgl-edp-keep -wex-edp-fix-training",
            "csr-active-config": b"\x43\x0a\x00\x00",
            "prev-lang:kbd": b"",
            "run-efi-updater": "No",
        },
    }
    c["NVRAM"]["Delete"] = {
        "4D1EDE05-38C7-4A6A-9CC6-4BCCA8B38C14": ["DefaultBackgroundColor"],
        "4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102": ["rtc-blacklist"],
        GUID: ["boot-args", "ForceDisplayRotationInEFI", "csr-active-config"],
    }
    ok("NVRAM: Intel boot-args (no nvfb/nvaccel/amfi), csr 0x0A43, no nullmoth-remove")

    g = c["PlatformInfo"]["Generic"]
    g["SystemProductName"] = "MacBookPro16,2"
    g["SystemSerialNumber"] = serial
    g["MLB"] = mlb
    g["SystemUUID"] = uu
    g["ROM"] = bytes.fromhex(rom)
    c["PlatformInfo"]["Automatic"] = False
    c["PlatformInfo"]["UpdateSMBIOSMode"] = "Custom"
    ok("PlatformInfo: MacBookPro16,2 with this machine's own serials")

    c["DeviceProperties"]["Add"] = {
        "PciRoot(0x0)/Pci(0x1f,0x3)": {"layout-id": bytes.fromhex("15000000"),
                                       "hda-gfx": "onboard-1"},
    }
    c["DeviceProperties"]["Delete"] = {}
    ok("DeviceProperties: ALC287 layout-id 21")

    sec = c["Misc"]["Security"]
    sec["ScanPolicy"] = 0
    sec["SecureBootModel"] = "Disabled"
    sec["AllowSetDefault"] = True
    sec["BlacklistAppleUpdate"] = True
    sec["DmgLoading"] = "Signed"
    sec["ExposeSensitiveData"] = 6
    sec["HaltLevel"] = 2147483648
    sec["Vault"] = "Optional"
    b = c["Misc"]["Boot"]
    b["HideAuxiliary"] = False
    b["Timeout"] = 10
    b["ShowPicker"] = True
    b["PickerMode"] = "Builtin"
    b["PickerAttributes"] = 0
    b["LauncherOption"] = "Disabled"
    b["LauncherPath"] = "Default"
    c["Misc"]["Entries"] = []
    c["Misc"]["Tools"] = [
        {"Arguments": "", "Auxiliary": False, "Comment": "Reset the NVRAM",
         "Enabled": True, "Flavour": "Auto", "FullNvramAccess": True,
         "Name": "ResetNvramEntry", "Path": "ResetNvramEntry.efi",
         "RealPath": False, "TextMode": False},
    ]
    ok("Misc: HideAuxiliary off (the recovery entry stays visible), Reset NVRAM tool")

    c["UEFI"]["Drivers"] = [
        {"Arguments": "", "Comment": "Used for emulated NVRAM", "Enabled": True,
         "HideVerbose": False, "LoadEarly": True, "Path": "OpenVariableRuntimeDxe.efi"},
        {"Arguments": "", "Comment": "Needed for non-NVRAM compatible macOS", "Enabled": True,
         "HideVerbose": False, "LoadEarly": True, "Path": "OpenRuntime.efi"},
        {"Arguments": "", "Comment": "Filesystem driver for HFS+", "Enabled": True,
         "HideVerbose": False, "LoadEarly": False, "Path": "OpenHfsPlus.efi"},
        {"Arguments": "", "Comment": "Reset NVRAM", "Enabled": True,
         "HideVerbose": False, "LoadEarly": False, "Path": "ResetNvramEntry.efi"},
    ]
    uq = c["UEFI"]["Quirks"]
    uq["EnableVectorAcceleration"] = True
    uq["ReleaseUsbOwnership"] = True
    uq["RequestBootVarRouting"] = True
    uq["ResizeGpuBars"] = -1
    uq.pop("ProvideCpuGdt", None)
    ok("UEFI: OpenRuntime + OpenVariableRuntimeDxe + OpenHfsPlus + ResetNvramEntry")

    p = os.path.join(OUT, "OC", "config.plist")
    with open(p, "wb") as f:
        plistlib.dump(c, f, sort_keys=True)
    ok("config.plist written (%d bytes)" % os.path.getsize(p))


def validate():
    print("\n=== ocvalidate ===")
    exe = os.path.join(KIT, "01-bootloader", "OpenCore-1.0.8-RELEASE", "Utilities", "ocvalidate", "ocvalidate.exe")
    r = subprocess.run([exe, os.path.join(OUT, "OC", "config.plist")], capture_output=True, text=True)
    out = (r.stdout or "") + (r.stderr or "")
    for line in out.splitlines():
        print("   " + line)
    check(r.returncode == 0, "ocvalidate passes")


if __name__ == "__main__":
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    build_tree()
    s, m, u, r = write_smbios()
    build_config(s, m, u, r)
    validate()
    print("\nFAILURES: %d" % len(fails))
    for f in fails:
        print("  - " + f)
    sys.exit(1 if fails else 0)
