# Project history — Hackintosh (AMD) on the Ryzen 5 1600

> **This is the chronicle.** For the compiled, task-oriented deep dives see
> **[README.md](README.md)** and **[docs/](docs/)** — in particular
> [03-gpu-nulmoth.md](docs/03-gpu-nulmoth.md),
> [04-wifi-realtek.md](docs/04-wifi-realtek.md) and
> [05-troubleshooting-log.md](docs/05-troubleshooting-log.md). The session
> screenshots are in [docs/screenshots/](docs/screenshots/README.md), and
> **[HANDOVER.md](HANDOVER.md)** is the context summary for anyone picking the
> project up.

Everything that was tried, what broke, why it broke, and what the machine
looks like now. Written so a future session (or a tired human) does not have
to rediscover any of it.

- **Operating rules** live in [`AGENTS.md`](AGENTS.md). This file is the *why*.
- The original kit documentation is in [`START-HERE.md`](START-HERE.md).
- Repository: <https://github.com/PawanKumar-Dev/hackintosh-amd>

---

## 1. The machine

| Part | Detail |
|---|---|
| CPU | AMD Ryzen 5 1600 (Zen, 6c/12t, no iGPU) |
| Motherboard | ASUS PRIME A320M-K (AMD B350/A320 chipset, PCIe x8 slot) |
| GPU | NVIDIA GeForce GTX 1650 (TU117, `10de:1f82`, subsys `1458:3fcb`), 4 GB VRAM, PCIe x8 |
| Storage (macOS) | 240 GB WD Green `WDS240G2G0A` — `disk0`, APFS, macOS 15.8.3 |
| Storage (stick) | 1 TB TOSHIBA `MQ01ABD100` USB — `disk2`: `disk2s2` = `MACOSOC` (2 GB FAT32 ESP), `disk2s3` = `MACOS-SETUP` (998 GB exFAT) |
| Wi-Fi | Realtek RTL8188EUS USB dongle, USB ID **`0bda:8179`** |
| SMBIOS | MacPro7,1 |
| macOS | 15.8.3 Sequoia (24H241) |
| OpenCore | `DBG-109-2026-10-21` (1.0.9 base) |
| GPU driver | NullMoth **3.2** (NVIDIA open GPU kernel modules r610, GSP 620.70.06) |

---

## 2. What the machine looks like now (the working reference)

### 2.1 Boot path — this single fact explains a lot

The stick is booted through the **fallback path** `\EFI\BOOT\BOOTX64.EFI`, so
OpenCore's root is `EFI/BOOT/`, **not** `EFI/OC/`. Proof from the boot log:

```
OC: Booter path - \EFI\BOOT\BOOTX64.EFI
OC: Loaded configuration of 49401 bytes      ← that is EFI/BOOT/config.plist
OC: Prelinked injection Lilu.kext           ← kexts come from EFI/BOOT/Kexts
```

Consequences learned the hard way:

- **`EFI/BOOT/config.plist` is the effective config.** `EFI/OC/config.plist` is
  never read on this machine. Both copies are kept identical anyway.
- **Kexts load from `EFI/BOOT/Kexts/`** (and `EFI/OC/Kexts/` as a mirror).
  Every kext change must go into **both** directories.
- The internal SSD has its own copy of this OpenCore, and *that* is the one
  that boots when the stick is unplugged.

### 2.2 Internal SSD — the experiment surface

`EFI/BOOT/config.plist` (and its `EFI/OC` twin):

```
NVRAM.Add  7C436110-…:boot-args =
  -v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4
  -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
  ipc_control_port_options=0 nvrmsettle=10000
NVRAM.Add  7C436110-…:csr-active-config = 0x0A43   (bytes 43 0A 00 00)
NVRAM.Delete 7C436110-… = boot-args, ForceDisplayRotationInEFI,
                             csr-active-config, nullmoth-remove
Misc.Boot.HideAuxiliary = true      Misc.Boot.Timeout = 120
Misc.Security.ScanPolicy = 0        SecureBootModel = Disabled
Kernel.Block = com.apple.iokit.IONDRVSupport / Exclude / enabled
Kernel.Add   = Lilu, WhateverGreen, VirtualSMC, AppleALC, AMFIPass,
               USBToolBox, RtWlanU, RtWlanU1827, UTBMap,
               AppleMCEReporterDisabler, CtlnaAHCIPort, RealtekRTL8111,
               RestrictEvents, SMCSuperIO
Misc.Boot.Entries = "macOS 15 (internal SSD" (static device path, see §5.4)
Tools = "1401: Remove NVIDIA driver", "1401: Start once without NVIDIA driver"
```

Verified result: **GTX 1650, VRAM 4 GB, Metal 3, 1920x1080 @ 60 Hz**, display
owned by `NVRM/NVRMDisplay/NVRMFramebuffer/AGPM`, `IONDRVFramebuffer` blocked.

### 2.3 USB stick — the GPU-free fallback

```
boot-args = -v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff
ScanPolicy = 0        HideAuxiliary = false      (full picker, recovery reachable)
Kernel.Add = … RtWlanU.kext, RtWlanU1827.kext …      (the vendor Wi-Fi driver, on both ESPs)
NVRAM.Delete = boot-args, ForceDisplayRotationInEFI, csr-active-config
                                       (NO nullmoth-remove -> the removal tools still work)
```

Zero GPU values (`nvfb`, `nvaccel`, `amfi=0x80`, `nvrmsettle`,
`ipc_control_port_options` all count **0**), and the stick's OpenCore is
untouched by GPU experiments. Baseline copies of both configs are kept at
`_work/safe-baseline/` (Lenovo) and `MACOS-SETUP/safe-baseline/` (stick);
`06-tools/restore-stick-safe.ps1` restores them from the Lenovo.

### 2.4 Wi-Fi

- **Both ESPs** → the **vendor Realtek driver** (`RtWlanU.kext` +
  `RtWlanU1827.kext`, injected by OpenCore) plus the vendor stack in
  `/Library/Application Support/WLAN/`: `StatusBarApp.app` (the user
  LaunchAgent `WlanAC`), `RtWlanHelper` (the root LaunchDaemon
  `Wlan.SoftwareDaemon`), the archived profile store and the generated
  `profile1x.rtl`. Result: `en1` is the dongle, the network service is called
  "802.11n NIC", it takes a DHCP address, and it **re-connects by itself**
  after an unattended cold boot.
- The **native** `RTL8188EAirport.kext` v0.9.10 was tried and **abandoned** —
  it loads but never attaches at boot (§6). It is kept in `05-wifi/kexts/` for
  reference only and is installed nowhere.
- Parked: our own `com.mcode.wifi` daemon
  (`/Library/LaunchDaemons/com.mcode.wifi.plist.disabled-<timestamp>`, script
  `~/mcode-wifi-daemon.sh`) — the Realtek `osx` shim never receives scan
  results, so it can never associate.

---

## 3. The GPU story, in order

### 3.1 It started as a 5 MB display

macOS installed and booted fine from the internal SSD, but the card was never
accelerated: `system_profiler` showed **VRAM 5 MB**, no Metal line. The RTX-class
driver was not installed yet; the display was Apple's generic framebuffer for an
unsupported PCI display device.

### 3.2 Installing the driver made the machine unbootable

The 1401 app (Realtek-independent; it manages the NullMoth driver and edits
OpenCore) was installed with driver **2.7.2**, later **3.1**. The app writes
the GPU arguments into the OpenCore configs:

```
nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth
amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0
nvrmsettle=10000          (+ nv_disable=1 removed)
```

**Every boot with those arguments froze at `EXITBS:START`** and the machine
auto-rebooted. Upstream's own troubleshooting notes call this the CPU
core-layout / memory-map signature of an AMD boot, and the driver changelog
says the freeze is a *card-specific* BAR1 relocation problem.

### 3.3 The app kept re-arming the arguments

Each launch of the 1401 app re-wrote the configs, so the machine kept
freezing again. The escape hatch was the picker's own tool:
**`1401: Remove NVIDIA driver`** (press **Y**) → the driver files are removed,
the kernel collection is rebuilt, and the Mac boots again — with the 5 MB
display.

**Side effect that cost hours:** that tool sets the NVRAM variable
`7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove = 1`, and **nothing
clears it when the driver is reinstalled by hand**.

### 3.4 Driver 3.2

Installed by hand from the tarball (no app), which is what upstream documents
for a manual install:

```bash
cd /Volumes/MACOS-SETUP/NullMoth
export NULLMOTH_FW_RUN="$PWD/NVIDIA-Linux-x86_64-620.70.06.run"
tar -xzf nullmoth-nvidia-3.2.tar.gz && cd pkgroot && sudo ./install.sh
```

`NULLMOTH_FW_RUN` is the important part: the package does **not** ship the GSP
firmware, it fetches it from NVIDIA's `.run` and verifies it against a pinned
SHA‑256. Without it the installer tries to download 550 MB from
download.nvidia.com. The installer rebuilds the Auxiliary Kernel Collection with
`kmutil`, so **the kexts are not injected from the EFI** (upstream is explicit:
*"do not also inject them from EFI/OC/Kexts"*).

3.2 **fixed the freeze** — the driver changelog for 3.2 says a card whose BAR1
moves could freeze with the verbose screen on; that is exactly our symptom.

### 3.5 The display was still 5 MB — the real root cause

With 3.2 the machine booted, the driver was loaded, the card was claimed — and
the display was still the generic 5 MB one. The kernel log said:

```
(NVRMFB) NVRMFB: driver off - firmware framebuffer 1280x1024 rowbytes 5120 in BAR2 lights the screen
(NVAccel) NVAccel: NVIDIA display device 10de:1f82 class 03.00 - claiming
(NVRM) NVRM: boot guard: start 1 without a display so far (the driver turns itself off after 2)
```

Reading upstream's `kexts/NVRMFB/nvrm_off.h` explained it:

```c
if (PE_parse_boot_argn("-nvoff", …)) return true;   // not our case
…
if (flag) { flag->release(); return true; }           // ← the stale flag
return guard;                                          // guard count was 0
```

`nvrm_driver_off()` returned **true** because of the leftover
`nullmoth-remove` flag. In that mode NVRMFB does not provide a framebuffer at
all; it publishes the *firmware's* raster instead — the 5 MB one.

**Fix (upstream's own remedy):** put `nullmoth-remove` in
`NVRAM → Delete → 7C436110-…` so OpenCore removes the flag at every boot, and
delete it once by hand:

```
sudo nvram -d 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove
```

After that the driver came up properly: **VRAM 4 GB, Metal 3, 1920x1080**.

### 3.6 `IONDRVSupport` cannot be blocked on macOS 15.8.3

Upstream says to exclude `com.apple.iokit.IONDRVSupport` so Apple's legacy
framebuffer does not steal display index 0 from NVRMFB. On this machine:

```
OCAK: com.apple.iokit.IONDRVSupport not in Boot KC, using kernel stub for symbol-only deps
OC: Prelinked blocker (Exclude) result 0 for com.apple.iokit.IONDRVSupport - Unsupported
```

`kmutil inspect` confirms the kext now lives in the **sealed
`SystemKernelExtensions.kc`**, not the BootKC, and OpenCore only patches the
BootKC. So the exclusion is structurally impossible on 15.8.3 — **and it does not
matter**: with the driver *on*, the driver's own `NVRMFBClaim` holds the
IOFramebuffer match category and blocks `IONDRVFramebuffer` itself:

```
(NVRMFB) NVRMFB: NVRMFBClaim holds the IOFramebuffer match category on GFX0 - IONDRVFramebuffer blocked
```

Keep the exclusion in the config anyway — it is correct on macOS versions
where the kext still lives in the BootKC.

### 3.7 The boot guard

The driver counts starts in `nullmoth-nv-starts`; two starts without a display
turn the driver off on the next boot. A successful start clears the counter
(`nullmoth-nv-ok = 1`). If the driver ever misbehaves, that counter is the
first thing to look at.

---

## 4. The OpenCore picker

### 4.1 The mistake worth remembering

To retire the recovery entries, `Misc → Security → ScanPolicy` was set to
`3` (FILE_SYSTEM_LOCK | DEVICE_LOCK, no allow-list). Result: **the picker
showed only the two 1401 tools and Reset NVRAM — no macOS entry at all.**

Why: `ScanPolicy` does not just filter the scan, it also empties the list of
partition handles, and a custom entry still has to resolve its device path
against that list ("*Locate the device handle in the list of partition handles
(ignore it if missing)*"). No handles, no entry.

**Correct approach:** `ScanPolicy = 0` (scan everything, no lock) plus
`Misc → Boot → HideAuxiliary = true`. OpenCore marks macOS recovery entries
(and system entries like Reset NVRAM) as *auxiliary*; hiding auxiliary entries
keeps the working macOS entry visible while pushing the recovery ones behind
**Spacebar** (Extended Mode). Nothing is deleted — the recovery is still
reachable.

### 4.2 The current picker (internal SSD)

```
macOS 15 (internal SSD)              ← our static entry
Macintosh HD                         ← auto-scanned macOS 15
1401: Remove NVIDIA driver
1401: Start once without NVIDIA driver
Reset NVRAM
```
Spacebar reveals the recovery entries.

### 4.3 The static entry (and the path syntax)

The auto-scanned `Macintosh HD` entry was observed to *disappear intermittently*
(an APFS/Preboot scan race), so a static entry was added as a deterministic
fallback:

```
PciRoot(0x0)/Pci(0x1,0x3)/Pci(0x0,0x1)/Sata(0x1,0xFFFF,0x0)/HD(1,GPT,DF07E8EC-4435-43CC-B9BC-97D89DC45A54,0x28,0x64000)/VenMedia(BE74FCF7-0B7C-49F3-9147-01F4042E6842,A6D60DDC4C14554EA50BD8AC46B6DCF4)/\F9BDB3AC-C66E-4A41-8464-405CFF023881\System\Library\CoreServices\boot.efi
```

**The file part uses backslashes.** OpenCore does *not* validate custom entry
paths ("*these values are not checked*"), so a forward-slash variant silently
produces an entry that cannot boot.

### 4.4 The "Macintosh HD (dmg)" mystery

Early on, the picker offered `Macintosh HD (dmg)` — the *installerOS* chain —
and that entry reached the desktop when the plain `Macintosh HD` would not.
That was the installer volume group in the Preboot, not a broken entry; it
disappeared once the internal SSD's OpenCore was booted directly.

### 4.5 OpenCore stopped writing its boot logs (and why)

Logs on both ESPs stopped at ~16:50 even though boots continued. Cause:
**macOS (and the 1401 app) wrote to the ESP**, leaving the FAT32 dirty, and
OpenCore silently fails to write its log to a dirty filesystem. Fix: `fsck_msdos -y`
the ESP after unmounting it, before a boot whose log matters. This is also why
the `2026-12-05-173044` log we eventually read is stamped in **UTC** (17:30 UTC =
23:30 IST) — do not confuse the file timestamps with local time.

---

## 5. The macOS host quirks that cost time

### 5.1 `python3` is a trap

`python3` on the Mac is only the Xcode Command Line Tools stub and triggers a
multi-gigabyte download. Use `plutil` / `PlistBuddy` there. Python is fine on
the Lenovo (3.12.10) — all the plist surgery was done there and pushed over.

### 5.2 Mounting the internal ESP

```
sudo fsck_msdos -y /dev/disk0s1
sudo mount_msdos /dev/disk0s1 /tmp/efi
```

- `diskutil mount disk0s1` **fails for a non-root user** ("Volume on disk0s1
  failed to mount").
- `mount_msdos` **does not support `-o uid=`/`gid=`** ("option not supported").
  To make the mount writable by the normal user afterwards: `chmod -R a+rwX
  /tmp/efi` as root (the mount is then usable for edits over SSH).
- `mount` reports the mount point as `/private/tmp/efi` (macOS symlinks
  `/tmp` → `/private/tmp`), which matters when scripting around it.

### 5.3 `SSDT-HPET.aml` is not a real AML file

The file on the stick is **plain ASL source text** (366 bytes), not compiled
AML. OpenCore rejects it ("Failed to add ACPI SSDT-HPET.aml - Invalid
Parameter", "Inserted ACPI table has length mismatch"). It is **disabled** in
the config now. It is only needed for a Darwin 21 (Monterey) recovery, which
still cannot boot here. No compiled copy was found upstream (dortania tree
empty, OcBinaryData 404). A real one would have to be compiled locally.

### 5.4 The 1401 app edits *every* OpenCore it finds

The app rewrites `boot-args` in all OpenCore configs it discovers, on every
launch, and it adds `nullmoth-remove` to `NVRAM → Delete`. That is the source
of the repeated freezes. The stick's config is deliberately left out of the
app's reach by keeping the GPU values out of it.

### 5.5 `nvram` writes from macOS are unreliable

`nvram boot-args=…` from inside macOS does not stick. Use the config's
`NVRAM.Add` + `NVRAM.Delete` pair; OpenCore rewrites the value at every boot.

### 5.6 Scripts must be LF without BOM

BOM breaks `bash`; CRLF breaks `sed` and Apple tooling. Every script written
for the Mac is stored UTF‑8, no BOM, LF, and `.gitattributes` pins
`* text=auto eol=lf` so a clone on Windows cannot reintroduce CRLF.

---

## 6. The Wi-Fi story

### 6.1 The original stack

| Piece | Role |
|---|---|
| `RtWlanU.kext` + `RtWlanU1827.kext` | Realtek's vendor driver (wpa_supplicant based) |
| `StatusBarApp` (Realtek's own menu bar app, `/Users/pk/StatusBarApp`) | scans, joins, shows status |
| `RtWlanHelper` | privileged helper the app calls via `/usr/bin/sudo` |
| `/Library/Application Support/mcode-wifi/profile1x.rtl` | root-only `wpa_supplicant` profile (SSID + PSK) |
| `/Library/LaunchDaemons/com.mcode.wifi.plist` → `~/mcode-wifi-daemon.sh` | our root daemon: every 20 s, if the interface has no IP and no supplicant runs, start one and request DHCP |

The daemon worked: **12 boots out of 12 connected** (23:48, 00:15, 01:05, 05:35, 12:50, 14:30, 15:20, 16:20, 17:15, 17:55, 18:30, 21:00 …).

### 6.2 The complaint, and why it happened

*Click the dongle icon → "Pro 5G by Wi-Fi is not connected"; click the network →
it asks for the password. Every time, after every reboot.*

Investigation:

- The app's saved-network list **did not exist**: no `ProfilesList.plist`
  anywhere on disk, no keychain item for `Pro 5G`, and the app's own
  preferences domain `com.realtek.utility.statusbar` had never been written.
- The app's log strings explain the flow: `joinNetwork[2]: Password get failed`
  → it asks its helper for the stored credential, the helper has none, so it
  prompts. **Apply** in the Profiles window was a **no-op** — no admin password
  was even requested, so the helper's privileged write never ran.
- The status line reflects the app's **own** supplicant session. The daemon's
  session keeps the link up, but the app cannot see it — which is why it said
  "not connected" while the machine was online.
- `networksetup` can never help here: with the vendor driver `en1` is not an
  AirPort interface ("en1 is not a Wi-Fi interface",
  "All Wi-Fi network services are disabled"), so `networksetup -setairportnetwork`
  always fails and macOS's own Wi-Fi menu stays empty.

### 6.3 The real solution (found by research)

`github.com/zexry619/RTL8188EAirport` — a **native IO80211/Airport** kernel
extension (itlwm frontend + OpenBSD `urtwn` HAL). Its IOKit personalities
include one dedicated to our adapter:

```
RTL8188EUSWrapper_Realtek   idVendor 3034 (0x0BDA)   idProduct 33145 (0x8179)
```

Because it attaches to Apple's own `IO80211Family`, **macOS stores the password
in the keychain and auto-joins** — the whole third-party stack (status bar app,
helper, `wpa_supplicant` profile, custom daemon) becomes unnecessary.

- v0.9.10, release archive SHA‑256
  `566f3186a9582eed0deb25ad048d7e2afb08e588f17c88389b7466142fab6428`
- Kext binary SHA‑256 `c32d7a6dd2548075e616a3be6981b4aacef60f136fec0074fb6078f64691e373`
- Built and benchmarked on macOS 15.8.1 Sequoia (we run 15.8.3)
- Its README names our kexts as the conflict: *"remove `RtWlanU.kext` or
  `RtWlanU1827.kext` … Having both loaded simultaneously will cause device
  access conflicts."*

The alternative found in the same search,
`github.com/chris1111/macOS-RTL-WIFI` 1.1.3, also remembers and auto-rejoins,
but it keeps a third-party menu bar app, exposes the adapter as an
Ethernet-style service rather than in macOS's Wi-Fi menu, and its notes flag a
DHCP problem on RTL8188EU dongles. The native Airport driver was chosen.

### 6.4 Known limitation of the old stack, kept for the record

The original daemon only started a supplicant when **none** was running. The app
kills the running supplicant when you click a network, so the dongle could sit
dead for as long as it took to notice — it stayed down for **10+ minutes** on
2026-12-06. The hardened daemon (`06-tools/mcode-wifi-daemon.sh`) recycles a
running-but-stuck supplicant after 180 s without an IP.

### 6.5 What the native driver actually does (2026-12-06, measured)

The swap to the native Airport driver was installed on the internal SSD
(`EFI/OC/Kexts` + `EFI/BOOT/Kexts` + `Kernel → Add`, vendor kexts dropped from
`Kernel → Add` and parked in `/Library/Extensions.disabled`). The driver
**loads** (`kmutil showloaded` → `io.github.zekri.RTL8188EAirport (0.9.10)`)
but does not **attach**:

| Event | Result |
|---|---|
| boot with the dongle already plugged | no driver log, no `wlan0`, no `Wi-Fi` service, the Wi-Fi toggle is greyed |
| replug the dongle **after** the driver started (10:29) | `AirportItlwm::init` + `LogIdentifier:wlan0` — it worked |
| reboot (10:34) | back to "no attach" |
| replug again (10:38) | nothing; `ifconfig -l` = `lo0 gif0 stf0 XHC0 XHC96 en0 utun0…` |

So the native driver needs the dongle to arrive *after* it has started, and
even that did not reproduce. Facts established while investigating:

- The kext is **not** in `/Library/Extensions` — it exists only as the
  OpenCore injection, so there is no AuxKC double load to blame.
- The firmware blob `rtl8188eufw.bin` (15262 B) is **embedded** in the kext
  binary at offset 386128 — no separate firmware file is missing.
- The matching personality `RTL8188EUSWrapper_Realtek`
  (`idVendor 3034` / `idProduct 33145` / `bInterfaceNumber 0` /
  `bConfigurationValue 1`) describes exactly this dongle.
- macOS 15 `kmutil` has **no `uninstall` subcommand** — it is `kmutil unload
  -b <bundle-id>` (stop the kext) and `kmutil rebuild` (rebuild the auxiliary
  collection).

Consequence: the internal SSD currently has **no working auto-connect Wi-Fi**,
and the machine is unreachable over SSH while in that state. The proven path
(the vendor driver + the hardened daemon) is still on the stick and can be
restored on the internal SSD with `06-tools/mcode-revert-wifi.sh`, which
restores the `config.plist.bak-nativewifi-*` backups the swap itself created.

### 6.6 Working on the Mac while it has no network

Three channels were set up on 2026-12-06 so the work can continue without SSH:

- **Paste relay** — phone USB tethering gives the Mac internet (it sits
  behind the phone's NAT, so SSH still fails), and `https://paste.rs` carries
  scripts in and reports out. `06-tools/mcode-remote-diag.sh` is the
  read-only diagnosis; `06-tools/mcode-up.sh` is the one-command runner.
- **The USB stick** — its exFAT data partition (`/Volumes/MACOS-SETUP` on the
  Mac, `E:` on the Lenovo) carries scripts in and reports out. Staged there
  on 2026-12-06: `mcode-up.sh`, `mcode-revert-wifi.sh`,
  `mcode-native-wifi-reload.sh`, `mcode-remote-diag.sh` (all LF, no BOM,
  `bash -n` clean).
- **`mcode-up.sh`** also mounts the internal SSD's ESP — it discovers the EFI
  partition itself instead of assuming `disk0s1`, repairs the FAT if it is
  dirty, and copies the newest `opencore-*.txt` log into the report, which is
  the ground truth for what OpenCore actually loaded.

### 6.7 Verification run (2026-12-06, from the Lenovo)

`06-tools/verify-all.py` checked 86 conditions and found **0 failures**:

- stick `EFI/BOOT` + `EFI/OC`: `-v` kept, no GPU boot-args, `nv_disable=1`
  and `-nvoff` present, `nullmoth-remove` **not** in `NVRAM → Delete`,
  `csr-active-config` 0x0A77 (baseline value), both resize-BAR quirks off,
  `ScanPolicy 0`, `HideAuxiliary False`, vendor kexts injected, native kext
  absent from `Kernel → Add` and from both `Kexts` folders;
- the stick's live configs are **byte-identical** to the baseline copies on
  the stick (`safe-baseline/`) and the Lenovo (`_work/safe-baseline/`);
- the cached internal-SSD config (`_work/live/`, installed 10:07): the exact
  GPU boot-args, `csr-active-config 0x0A43`, `NVRAM → Delete` =
  `boot-args, ForceDisplayRotationInEFI, csr-active-config,
  nullmoth-remove`, `ScanPolicy 0`, `HideAuxiliary True`, native kext in
  `Kernel → Add` with no vendor kext, the "macOS 15 (internal SSD)" entry,
  `SSDT-HPET.aml` disabled, `IONDRVSupport` block entry present.

Not verifiable from the Lenovo while the Mac is dark: the live contents of the
internal SSD's ESP, the driver log, and whether the dongle enumerates at all.

### 6.8 The Realtek stack, decoded (2026-12-06)

The vendor's "Wireless Network Utility" is not a driver plus a menu bar app. It
is a three-part system with a strict install layout, and **none of it was
present on this machine** — which is the real reason the network was forgotten
after every reboot:

```
/Library/Application Support/WLAN/StatusBarApp.app      the app (wpa_supplicant + UnPref inside)
/Library/Application Support/WLAN/RtWlanHelper           root, mode 4755 (setuid)
/Library/Application Support/WLAN/ProfilesList.plist     the saved networks
/Library/Application Support/WLAN/profile1x.rtl          the generated wpa profile
/Library/Application Support/WLAN/com.realtek.utility.wifi/wifiUtility.plist
                                                         the app's own prefs ("Last Network", language)
/Library/Application Support/WLAN/com.realtek.utility.wifi/<mac>rfoff.rtl
                                                         the per-adapter RF state
/Library/LaunchDaemons/Wlan.SoftwareDaemon.plist        runs the helper as root
/Library/LaunchAgents/WlanAC.plist                       runs the app at login
```

The app talks to the helper over the Mach port
`com.realtek.utility.daemon.cfport` and to its own `wpa_supplicant` over
`/var/tmp/com.realtek.utility.statusbar.socket`. The helper owns the profile
table (`initWifiProfiles`, `getDefaultProfileName`, `storeWiFiProfile`) and the
association (`setApplyProfileInfo`, `WirelessAssociate`).

How the pieces were found:

- the helper's and app's `strings` gave the paths, the profile format and the
  profile-state names (`initWifiProfile:[VALID]` vs `[DEFAULT]`);
- the vendor's own `Uninstall.command` (inside the app bundle) confirmed the
  layout — it removes `/Library/Application Support/WLAN` and
  `/Library/LaunchAgents/Wlan*.plist`;
- the app's own log (`~/Library/Logs/WlanAC.err.log`) then narrated its
  decisions: `EnableClientUtility::_lastNetStack lastObject]=Pro 5G`,
  `ERROR!! LastNetStack(Pro 5G)/Profile() mismatch`,
  `UpdateAssociatedNetwork :: missing connection item ( Pro 5G )`.

Three install traps, each one diagnosed from a log line:

| Trap | Symptom | Fix |
|---|---|---|
| `cp -R` breaks the bundle seal | `a sealed resource is missing or invalid`, `bAppSigned=0` | `sudo codesign --force --deep --sign - "<app>"` |
| agent logs under `/var/log` | `last exit code = 78: EX_CONFIG` | `StandardOutPath` must be user-writable (`~/Library/Logs/`) |
| missing aux directory | app aborts at `initWithPath:` | create `com.realtek.utility.wifi`, owned by the user |

The profile format is the app's own (`/tmp/555.plist`, written when the user
types the password):

```xml
<dict>
  <key>Pro 5G</key>
  <dict>
    <key>Channel</key><integer>1</integer>
    <key>NetworkType</key><false/>
    <key>Password</key><string>…</string>
    <key>PreferrAuth_Encry</key><integer>6</integer>
    <key>profilesState</key><integer>1</integer>
  </dict>
</dict>
```

**…and that is not the store.** The file the app reads back is
`/Library/Application Support/WLAN/com.realtek.utility.wifi/ProfilesList.plist`,
and it is an **NSKeyedArchiver** plist (2263 bytes, `$archiver =
NSKeyedArchiver`, the SSID as `NS.keys`/`NS.objects` pairs). Every
hand-written plain-dictionary plist — in the aux directory, in
`/Library/Application Support/WLAN/`, in the app bundle, in `/var/tmp`, in
`~/Library/…`, with the SSID as the top-level key, with `RealtekProfiles` or
`WiFiProfiles` as the top-level key, with `profilesState` 1/2/3/4, with the
profile nested under the BSSID — was **silently ignored**: the app loaded an
empty table, logged `ERROR!! LastNetStack(Pro 5G)/Profile() mismatch` and
asked for the password on every boot.

Only the app itself can write that archive. When the user finally typed the
password into the app's own join dialog, the trail showed the whole vendor
sequence run for the first time:

```
12:31:08 storeWiFiProfile:: addSSID:Pro 5G, CurrentDefaultProfile=Pro 5G
12:31:08 winCtrl_inputPasswordAndLink::BSSID: 023561553303
12:31:08 setApplyProfileInfo::Case 3
12:31:08 ApplyTheProfileAndTryToConnect ===>
12:31:08 [CYC] ApplyTheProfileAndTryToConnect(): stopWpaSupplicant!
12:31:09 WirelessAssoc(): WPA/WPA2
12:31:09 Disconnected => Connected
12:31:09 UpdateAssociatedNetwork:: Pro 5G [3] ==> [3]      ← the connection item exists
12:31:09 setDefaultProfileState::Pro 5G , State:1          ← the default profile is set
```

and the archived store appeared in the aux directory with the right size and
mtime. So the fix for "it forgets every reboot" was never a driver, a daemon
or a profile file: it was **the app's own install layout plus letting the app
write its own profile store**.

Also established: the helper's `wpa_supplicant` shim cannot associate on its
own (100 ms scan, the driver never reports results, the link stays
`Unauthorized`), so our old daemon was never a real auto-connect mechanism —
the vendor's app + saved profile is.

### 6.9 The GPU and Wi-Fi now coexist on the internal SSD

The internal SSD's OpenCore was reverted to the vendor Wi-Fi driver by
restoring the pre-swap backups (`config.plist.bak-nativewifi-20261206-100954`),
which carry the **GPU configuration unchanged**:

```
boot-args : -v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4
            -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
            ipc_control_port_options=0 nvrmsettle=10000
csr       : 0x0A43
Delete    : boot-args, ForceDisplayRotationInEFI, csr-active-config, nullmoth-remove
Kernel:Add: … RtWlanU.kext, RtWlanU1827.kext …
HideAuxiliary: true   ScanPolicy: 0   SSDT-HPET: disabled   IONDRVSupport: Exclude
```

Verified after the first cold boot from the internal SSD:

```
Chipset Model : NVIDIA GeForce GTX 1650
VRAM (Total)  : 4 GB
Metal Support : Metal 3
Resolution    : 1920 x 1080
en1           : inet 10.103.143.113  status: active
RtWlanU 1830.32.b27 loaded · native kext absent · nullmoth-remove not set
```

So the GPU and the Wi-Fi driver now live on the same machine, and the only
thing still missing is the *automatic* re-join: the app asks for the password
because it never persisted the profile through the helper.

### 6.10 The auto-connect, verified (2026-12-06 12:34)

With the vendor layout in place and the app allowed to write its own profile
store, the machine came back **on its own** after a cold reboot — no password
typed, no app interaction, nobody even logged in:

```
12:32:12  sudo shutdown -r now
12:34:27  SSH answers by itself

Booter path - \EFI\BOOT\BOOTX64.EFI            (internal SSD)
Prelinked injection RtWlanU.kext - Success     (vendor driver, injected by OpenCore)
Chipset Model : NVIDIA GeForce GTX 1650        VRAM 4 GB   Metal 3
en1 : inet 10.103.143.113   status: active
```

The **helper** does the work, not the app: `RtWlanHelper` is a root
`LaunchDaemon`, it starts during boot, reads the archived profile store and
applies it (the store's mtime moved to 12:34, during that boot, before any
login). The app is only the GUI; it starts at login as the `WlanAC`
LaunchAgent and lets you pick, join and repair networks by hand.

So the three mechanisms now in place:

| Who | What | Where |
|---|---|---|
| `RtWlanHelper` (root, boot) | reads the saved profile and associates | `/Library/LaunchDaemons/Wlan.SoftwareDaemon.plist` |
| `StatusBarApp` (user, login) | GUI: scan, join, Profiles window | `/Library/LaunchAgents/WlanAC.plist` |
| OpenCore | injects the vendor driver | `Kernel → Add` on the internal SSD |

Our old `com.mcode.wifi` daemon is now **parked**
(`com.mcode.wifi.plist.disabled-20261206-123533`): it fought the vendor
supplicant and could never associate on its own.

One thing worth keeping: the temporary `NOPASSWD` sudoers rule used during
this session (`/etc/sudoers.d/pk-nopasswd`) was **removed** again at the end —
the Mac is back to its normal password-protected sudo.

---


`PawanKumar-Dev/hackintosh-amd` — the project kit: OpenCore EFI, kexts, the
NullMoth driver setup, the Wi-Fi tooling, and the rules.

- The repository originally held an unrelated WordPress theme (`be_theme`).
  `main` was force-pushed to the Hackintosh project as requested; the theme's
  history was parked on `backup/be_theme-main` and that branch was later
  deleted on request — the repository now has exactly one branch, `main`.
- `.gitignore` keeps out everything over ~100 MB (the two macOS recovery
  `BaseSystem.dmg`s, NVIDIA's `.run`, driver tarballs) and the `_work` scratch
  area; the fallback baseline is explicitly kept.
- `.gitattributes` pins LF so the shell/AML scripts stay runnable on macOS.

---

## 8. How to reach the Mac from the Lenovo

```powershell
# run a shell script on the Mac (base64 transport, BOM/LF safe)
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Projects\hackintosh-amd\06-tools\macssh.ps1" -Script "<local>.sh"

# copy a file to the Mac
scp -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes "<local>" pk@10.103.143.113:/Users/pk/<name>

# quick state probe
ssh -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes pk@10.103.143.113 "sysctl -n kern.bootargs; cat /Library/NullMoth/driver-version; kmutil showloaded --list-only | grep nullmoth"
```

The Mac is `pk@10.103.143.113` (DHCP lease has been stable). Wi-Fi credentials
live in `~/mcode-kit/wifi-connect.txt` on the Mac and in `E:\wifi-connect.txt`
on the Lenovo — **never print the password**.

---

## 8b. The credential leak (2026-12-06) — and the fix

While auditing what the repository actually contained, a file that should not
have been in it turned up:

```
08-offline-installer/wifi-credentials.txt      the live SSID and the Wi-Fi password
08-offline-installer/macos-menu.sh             the same password, hard-coded twice
```

The repository is **public**, and the file had been committed in the very
first commit — so the password had been readable in every one of the 14
commits, for hours.

What was done, in order:

1. `git rm --cached` the credential file; replace it with
   `wifi-credentials.txt.example` (placeholders only) and git-ignore the real
   name.
2. Rewrite `macos-menu.sh` so it **reads** the SSID and the password from
   `wifi-credentials.txt` next to the script instead of carrying them, and
   print placeholders in its help text.
3. Find every path in every commit that contains the password —
   `git grep -l -F -- "$password" <commit>` over `git rev-list --all` — not
   just the obvious file. That is how the second one was found.
4. Rewrite the whole history with
   `git filter-branch --index-filter … --prune-empty --tag-name-filter cat
   -- --all`, dropping both files, then **force-push** `main` and the
   `v1.0.0` tag, re-create the tag on the rewritten commit and re-publish the
   release.
5. Delete `refs/original`, expire the reflog and `git gc --prune=now`, so the
   old blobs are gone locally too.
6. Verify from a **fresh clone**: `git grep` the password in every commit and
   in the working tree — zero hits.

**The password still had to be changed at the router.** A purge cannot
un-publish something that was already read; the only thing that invalidates a
leaked credential is rotating it.

Two rules that came out of it:

* **`.gitignore` is not a security control for a file that was already
  committed** — the history keeps it.
* **A public repository must never contain a credential, not even in a
  convenience file** — the offline installer reads its values from a file
  next to the script, and the script is the one thing that gets shared.

---

## 8c. "About This Mac" does nothing — an intermittent kernel crash

**Status: diagnosed, not fixed — accepted as a known limitation.**
The crash is caused by the **active** NullMoth driver, and the workarounds
are listed at the end of this section.

Symptom: the Apple-menu entry opens nothing. System Settings itself launches
fine, so the menu was not the problem.

The crash reports told the story — `~/Library/Logs/DiagnosticReports/System
Information-*.ips`, several of them during the day:

```
EXC_BAD_ACCESS · SIGBUS · "FS pagein error: 94 Bad message"
  mig_strncpy_zerofill
  io_registry_entry_from_path
  IORegistryEntryFromPath
  ASI_IsPlatformFeatureEnabled
  ASI_PhysicalMemoryIsUpgradable      ← AppleSystemInfo, a private framework
  -[ASPlatformInfo init]
  System Information
```

`System Information` asks the private `AppleSystemInfo` framework whether the
memory is upgradeable; that goes into `IORegistryEntryFromPath`, and the
**kernel faults while copying an IORegistry path**. A SIGBUS *inside* the
kernel's IORegistry means something registered an entry with a name string
the kernel cannot copy safely.

### A false lead, recorded because it nearly fooled us

The live patch set was compared against the repository's recommended one:

```
installed on the machine : 27 patches
patches-master.plist     : 25 patches   ← the recommended set
only installed:
   [18] CaseySJ  | probeBusGated | Disable 10 bit tags   (a second variant)
   [22] laobamac | thread_invoke, thread_dispatch       (a third thread patch)
```

A third thread-scheduler patch is exactly the kind that corrupts state which
only surfaces much later, so both extras were removed from all four configs
(each backed up as `config.plist.pre-patchfix-<timestamp>`).

After the reboot `System Information` launched **once** and survived — and
that was taken as the fix. It was not. The next click produced a **new**
report with **identical faulting frames**:

```
System Information-2026-12-06-145041.ips
   EXC_BAD_ACCESS · SIGBUS · KERN_MEMORY_ERROR at 0x00007ff824b97111
     mig_strncpy_zerofill
     io_registry_entry_from_path
     IORegistryEntryFromPath
     ASI_IsPlatformFeatureEnabled
     ASI_PhysicalMemoryIsUpgradable
```

The crash is **intermittent**, and the patch set was a coincidence.
**All four configs now match `patches-master.plist` exactly (25 patches)** —
worth keeping on its own — but it is not what fixed this.

### The A/B test that actually localised it

Booted the **GPU-free USB stick** (`nv_disable=1 -nvoff`, VRAM 5 MB) and
launched *System Information* three times:

```
attempt 1: crash reports = 6, System Information alive
attempt 2: crash reports = 6, System Information alive
attempt 3: crash reports = 6, System Information alive
→ no new crash
```

and the **About This Mac window renders perfectly** on that boot
(screenshot: `docs/screenshots/34-15-05-about-window-on-gpu-free-boot.png` —
Mac Pro 2019, Ryzen 5 1600, 8 GB DDR4, serial `F5KPZPY3P7QM`, macOS 15.8.3).

The subtlety that makes the result meaningful: the NullMoth kexts were
**still loaded** on the stick boot (they live in `/Library/Extensions`, so
the AuxKC loads them whatever OpenCore says) — the driver was merely
**inactive**. So it is not the kexts' presence that breaks the IORegistry,
it is the driver **doing its job**: `NVRM`/`NVRMFB` register their PCI
service, and one of those registrations leaves a name string that
`io_registry_entry_from_path` cannot copy.

| Boot | NVIDIA driver | "About This Mac" |
|---|---|---|
| USB stick | inactive | **works** |
| internal SSD | active | **crashes** |

### Why it was accepted rather than chased

The remaining candidates were
**WhateverGreen's GPU path rewriting** (it edits the GPU's IORegistry entry
and is only active when the card is enabled), **NullMoth's own registration**
(a different driver/GSP build), and **the `nvfb`/`nvaccel` arguments**
(untestable — removing them means no display at all). Each test is one config
edit plus one reboot, and none of them is guaranteed.

The bug is **cosmetic**: the GPU is at 4 GB / Metal 3, the Wi-Fi reconnects by
itself, `system_profiler` is healthy, and **System Settings → General →
About** opens and renders normally. Only the `System Information` app — which
is what the Apple-menu item launches — trips it.

**Workarounds:** use *System Settings → General → About* for the machine
information, or `system_profiler` from the Terminal.

**GitHub issue:** [#1 — "About This Mac" does nothing: System Information
crashes with SIGBUS in the kernel's IORegistry](https://github.com/PawanKumar-Dev/hackintosh-amd/issues/1)
(closed as *not planned*, with the full diagnosis, the A/B and the
workarounds).

**Lesson:** on an AMD Hackintosh, *extra* kernel patches are a reasonable
first suspect for a kernel-level crash — but "the crash stopped once" is not
proof. Compare the **faulting frames** of the new report against the old one
before declaring victory; here they were identical, which is what gave it
away. And the decisive tool was an **A/B boot**, not more reading of logs.

---

## 8d. The second verification pass (2026-12-06, afternoon)

Everything was verified a second time, from the repository **and** from the
machine, after the release and the handover document were published.

**Repository side — green.**

* `verify-clone.py` → 0 failures, 0 warnings.
* `verify-release.py` → 0 failures; both source archives contain exactly the
  every tracked file of the tag (the tag was rewritten during the purge and then
  moved to the clean tip, so neither the two credential files nor the `_work/`
  scratch are in it); `README.md` is byte-identical to the clone.
* The credential purge re-checked from a **fresh clone**: **every commit
  scanned, 0 hits**, working tree clean, `origin/main == HEAD`.
* 20 checksum files verified, 0 mismatched.
* The **published archives themselves** were scanned for the password (every
  blob of the tag, and both downloaded release archives): **0 hits**.
* The `v1.0.0` **tag was moved to the clean tip**. The old tag still shipped
  the 74 `_work/` scratch scripts and one `__pycache__` `.pyc` that had
  already been removed from `main`; the archives now contain exactly the
  every tracked file of the tag. The two copies in `_work/safe-baseline/`
  stay on purpose — they are the Rule 1 safeguard for the stick.

**Machine side — green.**

* Live state: GTX 1650, **4 GB, Metal 3, 1920×1080**; `en1` = 10.103.143.113;
  `com.realtek.driver.RtWlanU (1830.32.b27)` + the four `com.nullmoth.* (3.2)`
  kexts loaded; `kern.bootargs` exactly the GPU configuration of §2.
* The **stick's two live configs were hashed on the machine** and came back
  **byte-identical** to the repo's copies (`3e613e9e…` / `a7983f7a…`) — the
  1401 app had *not* rewritten them, so `09-final-configs/` is in sync with
  the stick, and the custom picker entry is still there.
* The stick's live boot-args are still the dormant GPU-free string
  (`nv_disable=1 -nvoff`, no `nvfb=1`), so Rule 1 holds.
* The four repo configs were cross-checked field by field with the new
  `06-tools/check-configs.py` → **0 failures** (25 patches each, `csr 0x0A43`
  vs `0x0A77`, `nullmoth-remove` in the internal's `Delete` list only,
  `HideAuxiliary true` on the internal only, `ScanPolicy 0`, the custom entry
  present, and `EFI/OC` ≡ `EFI/BOOT` inside each ESP).

**Two things the second pass corrected in the documentation:**

1. `docs/evidence/README.md` claimed the boot log's *"Loaded configuration of
   49400 bytes"* matched `09-final-configs/internal-BOOT.plist`. It no longer
   did: that file is **47697 bytes** today because the two extra AMD patches
   were removed afterwards (1703 bytes exactly). The log predates the cleanup;
   the text now says so.
2. A suspicion that the 1401 app had **removed the custom picker entry** from
   the configs was **wrong** — the live stick config still has
   `Misc.Boot.Entries` and is byte-identical to the repo's copy.

**One item still needs the user:** the internal SSD's live ESP cannot be read
without root, so the internal config's live hash is still unverified. The
script is staged (`06-tools/deep-verify-mac.sh`) and needs one short command
in the Mac's own Terminal.

**Closed on 2026-12-06 at 16:02 IST.** The user ran the staged script; the
internal SSD's ESP was mounted and hashed:

```
7b9f55b24eaa82f10859a99905a30449d527b2502f16979095d1aa5b6f843582   EFI/OC/config.plist     (46613 bytes)
333c6287b680aa0ae51abfefd84010ec4ce1d51d0d20e57eee8b01e2e1039b3d   EFI/BOOT/config.plist  (47697 bytes)
```

— **byte-identical** to `09-final-configs/internal-OC.plist` and
`internal-BOOT.plist`. The repository holds the configuration that is really
running, on both ESPs.

The run also produced a **new piece of evidence**: OpenCore's own log of the
boot the machine is running right now
(`opencore-2026-12-06-093956.txt`, copied to `docs/evidence/`), which says
*"Loaded configuration of 47697 bytes"* — the size of the repository's copy —
and shows `nullmoth-remove - Not Found` (the driver stayed on) and the vendor
Realtek kexts being injected.

**One lesson from that run:** the script's `umount` failed with *"Resource
busy"* and the `fsck_msdos` that followed therefore ran against a **mounted**
volume ("NO WRITE") and left the FAT **marked dirty** — which means OpenCore
would not write a log on the next boot. The fix is `sudo diskutil unmount
/dev/disk0s1` followed by `sudo fsck_msdos -y /dev/disk0s1`. The script was
corrected to do exactly that — and **proved** on the 2026-12-08 run: *"Volume
EFI on disk0s1 unmounted"*, a clean `fsck_msdos`, and a fresh boot log for the
19:37 boot.

---

## 8e. The guide audit (2026-12-07) — and the machine that vanished

A second pass over **the build guide** (`START-HERE.md`) asked a blunt
question: if a new person follows it, do they walk into the traps we hit?
The answer was **no** — the guide was strong on the Windows/build side and
silent on most of the hard-won lessons. Eleven defects were found and fixed:

* the **`nullmoth-remove` rule was missing entirely** (the 5 MB display);
* the **1401 app rewrites every OpenCore** — the GPU-free-fallback rule was
  absent;
* the **picker pitfalls** (`ScanPolicy = 0`, `HideAuxiliary`, the custom entry)
  were absent;
* the **working boot-args** were incomplete (`-v keepsyms=1`, `alcid=1`,
  `npci=0x2000`, `nvrmsettle=10000`);
* the **csr "union" claim was wrong** for the vendor stack (`0x0A43` is enough);
* the whole **macOS-side Wi-Fi procedure** — the vendor layout, the install
  script, the `NSKeyedArchiver` store, the three install traps — was missing,
  and the guide described the app's own installer, which is exactly what failed;
* the **ESP unmount + fsck rule** was missing;
* the guide pointed at **`MountEFI.bat`, which does not exist** (and MountEFI is
  a macOS tool anyway) — now the Windows `mountvol` route;
* the **kit-file count** was given as 21, then 23/23, then 38 — it is 42;
* "**WiFi will not work** until you replace the dongle" was simply wrong.

The guide now has a **§0** (the whole build on one page) and a **§3d**
(every pitfall, each with *what you will see / why / the exact fix*), and a new
`06-tools/verify-guide.py` fails if a pitfall, a file reference or a number in
the guide drifts from the repository.

**And then the machine vanished.** At 20:38 it was up, reachable, GPU at 4 GB /
Metal 3, `en1` active. By 21:00 SSH timed out, the old address answered
nothing, and a sweep of the whole /24 found **no host at all** — only this
Lenovo and the router. Two candidates, indistinguishable from the other side:
it **slept** (the known Turing sleep/wake bug), or the **link dropped** while
it was awake — the root helper associates the dongle *at boot*, and a link lost
later may not come back until the next boot. That question is now
**START-HERE.md §3d.15**, and the diagnosis is still open.

**Resolved on 2026-12-08.** The machine came back at **19:37:35** and — one
minute later, with nobody logged in — the root helper had rewritten the
profile store again: the **third** unattended auto-connect (2026-12-06 12:32,
2026-12-07 20:06, 2026-12-08 19:37). That boot's own OpenCore log
(`opencore-2026-12-08-140721.txt`, now in `docs/evidence/`) shows the internal
SSD loading **47697 bytes** — the repository's config — with the driver-off
flag absent and the vendor Realtek kexts injected, **with the stick plugged
in**. The GPU was still on, the driver-off flag
was still absent. The USB stick was plugged back in on that boot and **the
1401 app had not touched it**: both live stick configs hashed byte-for-byte to
the repository's copies, the boot-args were still the dormant GPU-free string,
and `NVRAM → Delete` still did **not** contain `nullmoth-remove` — Rule 1
holds. Whether the machine had slept or been powered off in the intervening
hours cannot be told from the network side, so §3d.15 keeps both candidates.

---

## 9. Verification commands that proved each step

```bash
# the GPU is really driving the display
system_profiler SPDisplaysDataType | grep -E 'Chipset|VRAM|Metal'
kmutil showloaded --list-only | grep nullmoth
log show --last 10m --predicate 'process == "kernel"' | grep NVRMFBClaim

# which OpenCore booted and with which args
nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path
sysctl -n kern.bootargs

# the driver-off flag
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove
nvram nullmoth-nv-starts          # absent = the guard is happy

# the OpenCore configs (mount the ESP first)
plutil -lint /tmp/efi/EFI/BOOT/config.plist
/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:7C436110-AB2A-4BBB-A880-FE41995C9F82:boot-args" /tmp/efi/EFI/BOOT/config.plist
```

---

## 10. Still open

| Item | State |
|---|---|
| **Wi-Fi auto-connect on the internal SSD** | **SOLVED 2026-12-06.** The vendor's Wireless Network Utility had to be installed in its own layout (`/Library/Application Support/WLAN/…`, helper setuid root, `Wlan.SoftwareDaemon` + `WlanAC`), and the profile store had to be written by the app itself (it is an `NSKeyedArchiver` plist in `com.realtek.utility.wifi/`). Verified by a cold boot that reconnected by itself — see 6.8 – 6.10. Note the macOS Wi-Fi *menu* stays greyed with the Realtek driver; that is how this vendor stack presents itself, the network itself is up |
| `nvfbhidpi` / scaling | the display runs 1920x1080 @ 60 Hz; HiDPI modes not configured yet |
| BAR1 ceiling | `nvAllocVram … REFUSED — BAR1 budget spent` — the firmware only offers a 64 MB BAR1. Enabling **Above 4G Decoding** + **Resizable BAR** in the BIOS would fix it. Cosmetic today, a performance limit under load |
| 929 GB volume | the stick's `MACOS-SETUP` exFAT partition is to be reformatted as APFS — **deferred by the user's decision** so the macOS installer payload stays on the stick |
| Recovery | the Darwin 21 recovery still cannot boot (needs a real compiled `SSDT-HPET.aml`). The macOS 15.8.3 recovery entry is hidden behind Spacebar but should work now that the invalid HPET table is disabled |
| Driver version | NullMoth 3.2 installed; 3.2 fixed the freeze. Upstream keeps moving — re-check the changelog before assuming 3.2 is current |
