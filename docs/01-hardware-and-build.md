# 01 — The hardware and the build

## The machine

| Part | Choice | Notes |
|---|---|---|
| CPU | AMD Ryzen 5 1600 | Zen, 6c/12t, no integrated graphics |
| Board | ASUS PRIME A320M-K | AM4, one M.2 slot, 4 × USB 3.0 + 2 × USB 2.0 |
| GPU | NVIDIA GeForce GTX 1650 (TU117) | 4 GB, driven by NullMoth 3.2 — see [03-gpu-nulmoth.md](03-gpu-nulmoth.md) |
| Ethernet | Realtek RTL8111 | `RealtekRTL8111.kext` from the repo's `02-kexts/` |
| Wi-Fi | Realtek RTL8188EUS USB dongle `0bda:8179` | 2.4 GHz only — see [04-wifi-realtek.md](04-wifi-realtek.md) |
| Storage | 240 GB SATA SSD | macOS lives here, `disk0`, ESP = `disk0s1` |
| Storage | 1 TB USB stick | two partitions: `MACOSOC` (2 GB FAT32 = an OpenCore copy) and `MACOS-SETUP` (998 GB exFAT = the installer payload + tooling) |
| RAM | 8 GB DDR4 | `sysctl -n hw.memsize` → 8 589 934 592 |

## The two ESPs, and why there are two

The machine boots from **two** different OpenCore installations, and that is
deliberate:

* **internal SSD `disk0s1`** — the real machine. GPU acceleration on, the
  vendor Wi-Fi driver, the compact picker.
* **USB stick `MACOSOC`** — the **GPU-free fallback**. Its boot-args are
  `-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff`: the
  NVIDIA driver is explicitly disabled, so if the GPU driver misbehaves the
  machine still boots to a usable display.

The stick's copy is what makes the whole project recoverable: it is the
"known-good state" that can be restored from
`_work/safe-baseline/` (on the Lenovo) or `/Volumes/MACOS-SETUP/safe-baseline/`
(on the stick itself) with `06-tools/restore-stick-safe.ps1` (Lenovo) or
`safe-baseline/restore-stick-safe.sh` (macOS).

**The stick boots through the fallback path** `\EFI\BOOT\BOOTX64.EFI`, so
OpenCore reads **`EFI/BOOT/config.plist`** there, not `EFI/OC/config.plist`.
Every change to the stick has to be applied to **both** copies.

## Why macOS boots at all on this CPU

Nothing in macOS supports AMD; the platform is made to boot by OpenCore plus
a small set of kernel patches:

* **`03-amd-patches/patches-beta.plist`** — the kernel patches for Zen. They
  are the "beta" set because they are what the macOS 15 installer on AMD
  needs; `patches-master.plist` is the alternative set. `AMD_Vanilla-README.md`
  in the same folder explains when each applies.
* **`AMFIPass.kext`** — lets the AMD kernel patches load under Apple's
  kernel integrity checks.
* **`boot-args`** — the AMD-specific switches. `-v` is deliberately kept on
  **every** boot configuration, so a failure can always be read off the
  screen; `keepsyms=1` keeps the symbols for that log.
* **SMBIOS `MacPro7,1`** — an Intel Mac that has the ports and the power
  behaviour the board can imitate most closely.

## The build order

The full, step-by-step build (including the exact order the 1401 app forces
on us, and the offline install path) is in **[../START-HERE.md](../START-HERE.md)**.
In short:

1. Flash `01-bootloader/` onto the internal SSD's ESP **and** onto the stick.
2. Load the kexts from `02-kexts/` into both EFI copies and configure
   `Kernel → Add` (see [02-opencore-configuration.md](02-opencore-configuration.md)).
3. Build the offline installer from `08-offline-installer/` (or use the
   recovery payload in `07-macos-installer/`).
4. Install macOS 15.8.3 to the internal SSD.
5. Install the GPU driver from `05-gpu-nvidia/`, then re-apply the GPU
   boot-args (the 1401 app rewrites *every* OpenCore it finds — see
   [03-gpu-nulmoth.md](03-gpu-nulmoth.md)).
6. Install the Wi-Fi stack from `05-wifi/` (see
   [04-wifi-realtek.md](04-wifi-realtek.md)).
7. Verify with the commands in [06-tools-reference.md](06-tools-reference.md).

## Still open

| Item | State |
|---|---|
| BAR1 ceiling | the firmware only offers a 64 MB BAR1 (`nvAllocVram … REFUSED — BAR1 budget spent`). Enabling **Above 4G Decoding** + **Resizable BAR** in the BIOS would lift it. Cosmetic today, a performance limit under load. |
| Recovery | the Darwin 21 recovery still cannot boot — it needs a real compiled `SSDT-HPET.aml`. The macOS 15.8.3 recovery entry is hidden behind Spacebar in the picker and should work now that the invalid HPET table is disabled. |
| 929 GB volume | the stick's `MACOS-SETUP` exFAT partition is to be reformatted as APFS — **deferred on purpose**, so the macOS installer payload stays on the stick. |
| **About This Mac** | the Apple-menu item opens the *System Information* app, which **crashes** while the NullMoth driver is active (an intermittent SIGBUS in the kernel's IORegistry path lookup). Use **System Settings → General → About** or \system_profiler\ instead. Diagnosed in PROJECT-HISTORY.md §8c and issue #1 |
| HiDPI | the display runs 1920×1080 @ 60 Hz; HiDPI modes are not configured. |
| Driver version | NullMoth 3.2 is installed and stable; upstream keeps moving, so re-check the changelog before assuming 3.2 is current. |
