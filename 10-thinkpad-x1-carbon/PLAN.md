# Plan — macOS 15.8.3 on the ThinkPad X1 Carbon Gen 9 (trial install)

**Target machine:** this Lenovo — *ThinkPad X1 Carbon Gen 9* (20XXS1KS0D), BIOS
`N32ETA2W` 1.78 (2026-07-23)
**Goal:** prove that macOS actually runs on this laptop, installed on the
**external Toshiba HDD** first — the internal NVMe stays on Windows.
**Hard requirement:** the Ryzen PC's stick configuration must survive intact.

---

## 0. What is already known (measured, not assumed)

| | |
|---|---|
| CPU | Intel Core **i5-1145G7** @ 2.60 GHz — Tiger Lake-H, 4C/8T, AVX2 ✓ |
| RAM | **32 GB** LPDDR4 (4267 MT/s) |
| iGPU | **Intel Iris Xe**, PCI `8086:9A49`, 15.9 GB shared, driver 32.0.101.7026 |
| Audio codec | **Realtek ALC287** (`VEN_10EC&DEV_0287`) + Intel SST `A0C8` |
| Touchpad | **ELAN** `ELAN0672` / `ELAN901C` over I²C HID (+ touch screen) |
| TrackPoint | ELAN TrackPoint (`ACPI\LEN0304`), PS/2-style |
| Wi-Fi | **Intel AX201** (Wi-Fi 6), currently connected to "Pro 5G" |
| Disks | C: = UMIS RPETJ256MGE2MDQ (NVMe, Windows) · D:/E: = **TOSHIBA MQ01ABD100** (the Ryzen stick) · F: = WD Elements 25A2 (NTFS, 232 GB free) |
| Ethernet | **none built in** — there is no Ethernet port on this model |

**Consequences that shape the whole plan**

1. macOS 15 on Tiger Lake is possible, but the iGPU is **not** natively driven by
   Apple: acceleration needs the community **WhateverXe** route (an unsigned
   payload → SIP must be reduced, `Lilu` + `AMFIPass` required). The Ryzen
   build already uses `amfi=0x80 amfi_get_out_of_my_way=0x1` and
   `ipc_control_port_options=0` — the exact flags that route needs ✓.
2. **No Ethernet port** → the macOS *recovery* installer cannot download
   macOS by itself. So the install must be **offline**, using the
   `InstallAssistant.pkg` payload + `UnPlugged.command` that are already on
   the Toshiba — which is exactly why the payload must be backed up, not just
   the EFI.
3. The AX201 does not work in the recovery environment either. Wi-Fi is a
   post-install item; the **Realtek dongle** (vendor driver, already working on
   the Ryzen machine) works on any Intel Mac and is the reliable fallback.

**Reference builds for exactly this machine** (both found and cross-checked):
`MaoRM93/ThinkPad-X1Carbon-Gen9-2021-HackintoshEFI` (OpenCore 1.0.8, SMBIOS
MacBookPro16,2, ALC287 **layout-id 21**, VoodooI2C + VoodooPS2) and the
r/hackintosh threads for an X1C9 with the *identical* i5-1145G7 (Sequoia 15.8.2
with WhateverXe; framebuffer works, Metal only with the graphics payload).

---

## Phase 1 — Back up the Ryzen PC's stick  *(running now)*

Source: **TOSHIBA MQ01ABD100** = `D:` MACOSOC (2 GB FAT32, the OpenCore EFI,
250 files) + `E:` MACOS-SETUP (929 GB exFAT, 18.7 GB used — the 14.9 GB
`InstallAssistant.pkg` payload, the NullMoth package, the 1401 macOS app, the
vendor StatusBarApp, `kit/`, `safe-baseline/`, `UnPlugged.command`, the
`mcode-*.sh` tools, `wifi-connect.txt`).

Destination: **`F:\ThinkPad-Project\RyzenStick-Backup\`** on the WD Elements
(232 GB free; your own data on that disk is untouched).

1. `MACOSOC-EFI\` — the whole EFI (52 MB, 250 files).
2. `MACOS-SETUP\` — everything except the mac/Windows debris (`.fseventsd`,
   `.Spotlight-V100`, `System Volume Information`, `$RECYCLE.BIN`).
3. `repo-critical\` — `09-final-configs/`, `patches-master.plist`,
   `docs/evidence/`, `SHA256SUMS.txt`, `HANDOVER.md`, `AGENTS.md`,
   `restore-stick-safe.ps1`, `_work/safe-baseline/`.
4. **Proof:** SHA-256 of every copied file vs. its source → `BACKUP-MANIFEST.txt`,
   plus `RESTORE-RYZEN-STICK.md` with the exact restore procedure.

**Nothing is deleted or repartitioned in this phase.**

---

## Phase 2 — Build the ThinkPad's OpenCore (on the Lenovo, no risk)

A *new* EFI. The kit's EFI is Ryzen-specific (MacPro7,1 SMBIOS, NVIDIA
boot-args, NullMoth, the AMD patch set) and **cannot boot this laptop**.

| | value | why |
|---|---|---|
| OpenCore | **1.0.8 RELEASE** (the kit's copy) | same version as the working Ryzen build |
| SMBIOS | **MacBookPro16,2** | the SMBIOS every Tiger Lake build uses; generate **your own** serials with the kit's GenSMBIOS |
| iGPU | `PciRoot(0x0)/Pci(0x2,0x0)` → `device-id` 9A490000, `AAPL,ig-platform-id` 02003A00 | Tiger Lake Iris Xe; acceleration needs WhateverXe (see below) |
| Audio | AppleALC + `alcid=21` | ALC287 → AppleALC supports layouts 11/13/**21**; layout 21 is what the X1C9 build uses |
| Touchpad | VoodooI2C + VoodooI2CHID + SSDT-XOSI + `-vi2c-force-polling` | ELAN over I²C |
| Keyboard/TrackPoint | VoodooPS2Controller **with its plug-ins listed explicitly** | OpenCore does not load nested plug-ins on its own |
| Wi-Fi | AirportItlwm (alpha) or itlwm + HeliPort; **IntelBluetoothFirmware** | AX201 |
| Bluetooth | IntelBluetoothFirmware + BlueToolFixup | AX201 |
| Storage | NVMeFix | the internal NVMe |
| EC / battery | ECEnabler, (YogaSMC/ReYogaSMC optional) | ThinkPad EC quirks |
| USB | USBToolBox + a **map built on this machine** | the kit's map is the Ryzen's |
| SSDTs | AWAC, EC, GPIO, PLUG, PMC, PNLF, RHUB, USBX, XOSI + the X1 Carbon DSDT patch | Ice Lake/Tiger Lake laptop set; **SSDT-RHUB is mandatory** — without it the boot stalls after *"[PCI configuration end]"* |
| Quirks (MAT) | AvoidRuntimeDefrag ✓, DevirtualiseMmio ✓, ProtectMemoryRegions ✗, ProtectUefiServices ✓, SetupVirtualMap ✓, EnableWriteUnprotector ✗, RebuildAppleMemoryMap ✓, SyncRuntimePermissions ✓, ProvideCurrentSlide ✗, EnableSafeModeSlide ✗ | the coherent modern-laptop set |
| Kernel patches | `AppleCpuPmCfgLock`, `AppleXcpmCfgLock` (+ `Force boot-args` only if needed) | Intel, **not** the AMD set |
| boot-args | `-v keepsyms=1 gfxrst=4 alcid=21 -vi2c-force-polling` | plus the AMFI flags once the unsigned graphics payload is added |
| csr-active-config | `0x0A43` now → `03080000` when WhateverXe's unsigned payload is installed | that payload needs SIP reduced |
| SecureBootModel | Disabled | unsigned kexts |

**Two-stage strategy (this is the important part):**

* **Stage A — the trial.** Conservative EFI: no experimental drivers, no
  unsigned payload. Goal: *does macOS install, boot, and show a display?*
  (framebuffer via WhateverGreen, no Metal expected).
* **Stage B — acceleration.** Add WhateverXe 0.8.x + the WhateverXe-Graphics
  payload (unsigned) with `Lilu` + `AMFIPass` (already in the kit ✓) and
  `csr-active-config 03080000`. This is the same shape as the Ryzen's
  NullMoth setup, so the AMFI flags carry over unchanged.

---

## Phase 3 — Partitioning (needs your go-ahead — this destroys the stick's layout)

Everything so far is additive. This step is not.

**Why the partition work is needed:** one disk cannot host two bootloaders —
the firmware picks *one* removable-media ESP. The Toshiba's `D:` is the
Ryzen's OpenCore; the ThinkPad needs its own EFI on the same physical disk.

**Plan (chosen so that nothing is destroyed until we are inside macOS):**

1. **On Windows (this Lenovo):** shrink `F:` (NTFS — Windows shrinks it
   natively) by ~2 GB → create a **1.5 GB FAT32** partition `TP-EFI` → copy the
   ThinkPad's OpenCore into it. Now the X1 Carbon can boot OpenCore from the
   **WD Elements** (F12 → USB) with the Toshiba untouched.
2. **In the macOS recovery Terminal** (booted from `TP-EFI`):
   * `diskutil resizeVolume disk2s3 300g` — shrink the Toshiba's exFAT
     partition from 929 GB to 300 GB. The payload **stays** on it, still
     readable and writable ✓ (Windows cannot shrink exFAT; macOS can).
   * `diskutil addPartition disk2 APFS "TP-Mac"` — create the macOS volume
     in the freed space.
   * run `/Volumes/MACOS-SETUP/UnPlugged.command` → the installer uses the
     **local payload**, so **no network is needed** ✓ (no Ethernet port on this
     laptop!).
   * install macOS 15.8.3 to `TP-Mac`.
3. **Afterwards:** copy the ThinkPad's EFI onto the Toshiba's `D:` partition →
   the laptop boots macOS from the Toshiba alone, and the WD Elements is free
   again.
4. **When the trial is over:** restore the Ryzen's stick from the backup
   (repartition 2 GB FAT32 + exFAT remainder, copy back, verify every hash).

---

## Risks, and what happens if they bite

| risk | consequence | fallback |
|---|---|---|
| Tiger Lake Iris Xe gives no Metal | the trial still answers "does macOS run" | add WhateverXe + graphics payload (Stage B); the conservative config still gives a framebuffer |
| the X1 Carbon's ACPI quirks (sleep, battery, brightness) | sleep/wake oddities | `sudo pmset -a disablesleep 1 hibernatemode 0` (the community workaround), SSDT-PNLF + BrightnessKeys for brightness |
| macOS on a spinning USB HDD | slow — the install and the OS will crawl | acceptable for a trial; a real install goes to the internal NVMe later |
| the recovery installer wants the internet | cannot download macOS | avoided by the offline payload (no Ethernet port on this laptop anyway) |
| ELAN touchpad not detected | no trackpad in macOS | `-vi2c-force-polling` is the known fix for the ELAN0672 |
| fingerprint reader | slow password prompts | NoTouchID kext |
| AirDrop / Continuity | not available on the AX201 | expected — the AX201 has no AWDL support |
| the Ryzen PC's stick | **destroyed if we partition it** | that is exactly what the Phase-1 backup is for — and nothing is touched until Step 2 of Phase 3 |

---

## Also worth knowing

* The repository `PawanKumar-Dev/hackintosh-amd` is **public** and currently
  contains the Ryzen machine's **real SMBIOS serials** in
  `09-final-configs/internal-*.plist`. They are not a password, but they are
  an identity. The ThinkPad's serials must **never** be committed anywhere —
  the new EFI stays in a private folder.
* Booting macOS from the external HDD means the laptop needs that drive
  attached; the internal NVMe keeps Windows for a real dual-boot later.
* Rebuilding this on the internal NVMe is the natural next step once the trial
  succeeds (the EFI is reusable as-is).

---

## Order of execution

1. ✅ Phase 1 — backup + hash proof + restore instructions *(running)*
2. Phase 2 — build the ThinkPad EFI on the Lenovo (additive, safe)
3. **STOP — your go-ahead** — Phase 3 step 1 (shrink `F:`, create `TP-EFI`)
4. Phase 3 steps 2–3 (inside macOS: shrink the exFAT, create the APFS volume,
   install offline, move the EFI across)
5. Phase 4 — boot from the Toshiba, verify, and (Stage B) add WhateverXe
6. Phase 5 — restore the Ryzen's stick from the backup
