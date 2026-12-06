"""Add the fake HPET device (SSDT-HPET.aml) to both OpenCore copies on the USB stick
and restore the app's own CPU-PM settings.

Why:
  * Apple's CPU power management needs a timer it can find. Darwin 17/21 (the
    installer kernels) wait forever for the HPET when no fake HPET device is
    present, which is the "No HPETs available... CPU(s) configured incorrectly"
    panic and the freezes we saw on the recovery boots.
  * ProvideCurrentCpuInfo is back to the app's value (true): the installed
    macOS 15 boots fine with it, and we need the recovery to boot too.
"""
import plistlib
import shutil
import sys
from pathlib import Path

ESP = Path(r"D:\EFI")
SSDT_SRC = Path(r"C:\Projects\hackintosh-amd\08-offline-installer\SSDT-HPET.aml")

for sub in ("OC", "BOOT"):
    cfg = ESP / sub / "config.plist"
    if not cfg.exists():
        print("skip", cfg)
        continue
    shutil.copy(cfg, str(cfg) + ".bak-hpet")

    with open(cfg, "rb") as fh:
        d = plistlib.load(fh)

    # 1. the fake HPET SSDT alongside the other ACPI tables
    acpi_dir = ESP / sub / "ACPI"
    acpi_dir.mkdir(parents=True, exist_ok=True)
    shutil.copy(SSDT_SRC, acpi_dir / "SSDT-HPET.aml")

    adds = d.setdefault("ACPI", {}).setdefault("Add", [])
    if not any(a.get("Path") == "SSDT-HPET.aml" for a in adds):
        adds.append({
            "Arch": "Any",
            "Comment": "Fake HPET - Darwin 17/21 CPU power management waits for a timer",
            "Enabled": True,
            "Path": "SSDT-HPET.aml",
        })
        print("added SSDT-HPET.aml to the ACPI list in", cfg)

    # 2. tell OpenCore to inject it
    q = d["ACPI"].setdefault("Quirks", {})
    q["ActivateHpetSupport"] = True

    # 3. back to the app's own CPU-PM setting (macOS 15 boots with it)
    d["Kernel"].setdefault("Quirks", {})["ProvideCurrentCpuInfo"] = True
    d["Kernel"].get("Quirks", {}).pop("ProvideCpuGdt", None)

    with open(cfg, "wb") as fh:
        plistlib.dump(d, fh, fmt=plistlib.FMT_XML)

    with open(cfg, "rb") as fh:
        c = plistlib.load(fh)
    g = "7C436110-AB2A-4BBB-A880-FE41995C9F82"
    print(f"--- {cfg}")
    print("   ACPI Add      :", [a.get("Path") for a in c["ACPI"]["Add"]])
    print("   HpetSupport   :", c["ACPI"]["Quirks"].get("ActivateHpetSupport"))
    print("   CurrCpuInfo   :", c["Kernel"]["Quirks"].get("ProvideCurrentCpuInfo"))
    print("   ProvideCpuGdt :", c["Kernel"]["Quirks"].get("ProvideCpuGdt"))
    print("   boot-args add :", c["NVRAM"]["Add"][g].get("boot-args"))
    print("   boot-args del :", c["NVRAM"]["Delete"].get(g))
    print("   SSDT file     :", (ESP / sub / "ACPI" / "SSDT-HPET.aml").exists())
