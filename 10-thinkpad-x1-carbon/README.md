# ThinkPad X1 Carbon Gen 9 — macOS 15.8.3 on an external HDD

A trial installation of macOS on this laptop, **on the external Toshiba HDD**
first, so the internal NVMe keeps running Windows. Built from the proven
Ryzen PC project in `C:\Projects\hackintosh-amd` — same OpenCore 1.0.8, same
tools, same discipline.

> **Nothing here is public.** This folder holds a real SMBIOS identity
> (`EFI\SMBIOS.txt`). Never commit it, never share it.

## The machine

| | |
|---|---|
| Model | ThinkPad X1 Carbon **Gen 9** (20XXS1KS0D), BIOS `N32ETA2W` 1.78 |
| CPU | Intel Core **i5-1145G7** (Tiger Lake-H, 4C/8T) |
| RAM | 32 GB LPDDR4 |
| iGPU | Intel Iris Xe, `8086:9A49` |
| Audio | Realtek **ALC287** → AppleALC layout **21** |
| Touchpad | **ELAN** over I²C → VoodooI2C + `-vi2c-force-polling` |
| TrackPoint / keyboard | PS/2 → VoodooPS2Controller (plug-ins listed explicitly) |
| Wi-Fi / BT | Intel **AX201** → AirportItlwm + IntelBluetoothFirmware |
| Fingerprint | Synaptics UWP WBDI (on the USB bus) |
| Disks | C: = UMIS NVMe (Windows) · D:/E: = TOSHIBA MQ01ABD100 (the Ryzen PC's stick) · F: = WD Elements |
| Ethernet | none built in — the install therefore runs **offline** from the local payload |

## What is here

| | |
|---|---|
| `EFI\` | the finished OpenCore EFI — **`ocvalidate` passes with no issues** |
| `EFI\SMBIOS.txt` | this machine's own serials — **private** |
| `PLAN.md` | the full plan: phases, the NullMoth→Tiger Lake mapping, the risks |
| `build-efi.py` | builds the EFI from the kit's OpenCore + the staged kexts/SSDTs |
| `map-usb.py` | builds `UTBMap.kext` for this machine, non-interactively |
| `stage-kexts.py` | extracts the downloaded kext archives into a staging folder |

## The USB map

`map-usb.py` drives the kit's patched USBToolBox mapper without its menus.
Four things had to be worked around to make it run unattended:

* `import wmi` builds pywin32's COM cache (minutes of CPU) — stubbed out;
* `Windows.py` ends with a leftover `e = WindowsUSBMap()` that runs the whole
  interactive tool at import time — the module is loaded without it;
* `BaseUSBMap.__init__` calls `monu()`, the top-level menu loop, which spins
  forever once the menus are patched out — replaced with a no-op;
* the property lookups run one full SELECT over every PnP entity per property
  per device — replaced with `Get-PnpDeviceProperty`.

Result: **60 seconds instead of many minutes**, and a map of this machine:

```
XHCI  (\_SB.PC00.XHCI, PCI 8086:A0ED)  9 ports
      HS01/SS01  USB-A #1        HS04/HS05  USB-C #1 (HS side)
      HS02       fingerprint     HS06/HS07  USB-C #2 (HS side)
      HS03       card reader     SS01/SS02  USB-A #1 and #2 (SS side)
      HS07       AX201 Bluetooth
TXHC  (\_SB.PC00.TXHC, PCI 8086:9A13)  5 ports
      HS01, SS01 internal, SS02/SS03 USB-C (SS side), SS04 internal
```

14 entries in total — under macOS's 15-port limit — and it drops only empty
internal ports.

## The configuration

Derived from the Ryzen PC's **working NullMoth config**, with everything
AMD/NVIDIA replaced by the Tiger Lake truth:

| | Ryzen (NullMoth) | This laptop |
|---|---|---|
| `DummyPowerManagement` | true | **false** (AMD-only) |
| kernel patches | the 25 AMD patches | **none** — `AppleXcpmCfgLock` is a quirk in 1.0.8 |
| `Kernel → Block` | IONDRVSupport | **empty** |
| boot-args | `nvfb=1 nvaccel=1 nvrmsettle=10000 amfi=0x80 …` | `-v keepsyms=1 alcid=21 -allow3d -igfxdvmt -disablegfxfirmware -vi2c-force-polling -wex-tgl-edp-keep -wex-edp-fix-training` |
| `csr-active-config` | 0x0A43 | 0x0A43 (raise to `03080000` when the WhateverXe graphics payload is installed) |
| `NVRAM → Delete` | incl. `nullmoth-remove` | without it |
| SMBIOS | MacPro7,1 | **MacBookPro16,2** with this machine's own serials |
| `HideAuxiliary` | true | **false** — the recovery entry must stay visible to install from |
| tools | the two "1401: Remove NVIDIA driver" entries | **Reset NVRAM** |
| quirks | AMD MAT set | `SetupVirtualMap` + `DevirtualiseMmio` + `ProtectUefiServices` + `RebuildAppleMemoryMap` |

**The Tiger Lake iGPU has no Apple driver.** The framebuffer works with
WhateverXe alone (so the installer has a display); **Metal needs the unsigned
`WhateverXe-Graphics` payload** installed afterwards, with `csr-active-config`
raised to `03080000`. That is stage B.

## The remaining steps (the destructive one needs a go-ahead)

1. ✅ back up the Ryzen PC's stick → `F:\ThinkPad-Project\RyzenStick-Backup`
   (1 088 files, every one hash-verified, before the WD Elements was removed)
2. ✅ build this EFI → `ocvalidate` clean
3. ⏸ **decide where the installer lives** (see below) — this is the one real
   design question left
4. ⏸ repartition the Toshiba: a **1.5 GB FAT32 ESP** (not 200 MB — that is
   where the Ryzen build hit *"not enough space in the EFI partition"*) plus
   the rest of the disk for the APFS volume; the installer creates the APFS
   volume in the free space
5. ⏸ boot the installer, install macOS to the APFS volume — **offline from
   the local payload, or over the network with an Ethernet dongle**
6. ⏸ install the WhateverXe-Graphics payload for Metal, then copy the EFI
   wherever it should live
7. ⏸ verify: Metal, Wi-Fi, audio, trackpad, sleep
8. ⏸ restore the Ryzen's stick from the backup when the trial is over

## Will "everything on the Toshiba" work?

**The Ryzen's failure does not repeat here.** That failure was caused by the
1401/NullMoth app: it rewrote `boot-args` in **every** OpenCore it could
reach, which armed the GPU on the GPU-free fallback stick, and the stale
`nullmoth-remove` NVRAM flag then dropped the card to the 5 MB framebuffer.
This laptop has **no NVIDIA card and no 1401 app**, so **nothing will rewrite
the OpenCore behind your back**, and the "keep the fallback GPU-free" rule
only ever concerned the Ryzen's stick, which stays untouched on `D:`/`E:`.

Three real wrinkles remain, all of them known:

1. **The ESP must be ≥ 1 GB.** A 200 MB ESP fails with *"not enough space in
   the EFI partition"* — that is exactly what the Ryzen build hit. Use 1.5 GB.
2. **The installer cannot live on the volume it erases.** This is the one
   genuine blocker of the "everything on the Toshiba" idea: the offline
   payload has to expand into a ~16 GB *Install macOS Sequoia.app* on the
   exFAT volume — the very volume that has to become the APFS target. Three
   ways out:
   * **a USB-C Ethernet dongle** — the installer gets the network and
     downloads macOS itself. `RealtekRTL8111.kext` is already in our EFI, so
     the dongle works in the recovery environment. **Recommended**: nothing to
     juggle, and the Toshiba can then be wiped and rebuilt cleanly.
   * the installer EFI (with `BaseSystem.dmg`, 843 MB) on the **internal
     NVMe**, in a 1.5 GB FAT32 partition carved out of `C:` — Windows shrinks
     NTFS natively — with the offline payload on the WD Elements while the
     install runs.
   * a **second small USB stick** that carries only the installer.
3. **macOS writing to the ESP leaves it dirty**, so the next boot produces no
   OpenCore log. Unmount and `fsck_msdos` after any macOS session that
   touched the ESP (§3d.9 of the build guide).

And one caveat about this particular drive: it is a 2.5" SATA disk in a USB
enclosure, and Windows reports it as **UAS**. If the installer cannot see
it, try another port, or the enclosure's USB 2.0 fallback — that is the usual
fix for a SATA disk behind UAS.
