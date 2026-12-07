# Hackintosh kit — Ryzen 5 1600 / ASUS PRIME A320M-K / GTX 1650

Everything you need to build the USB installer and boot macOS, already downloaded and verified.
Collected 2026-11-05. Total ~1.5 GB **including the macOS 15.8 Sequoia recovery installer**.

> ℹ️ This folder lives at `C:\Projects\hackintosh-amd`, outside any web root. Keep it that way —
> it contains a macOS image and binaries that shouldn't be served by Apache.

> ℹ️ **This document is the build guide.** The machine is built and working; for the
> deep dives, the failure log and the screenshots, start at **[README.md](README.md)**
> and **[docs/](docs/)**:
>
> | Document | What it covers |
> |---|---|
> | [README.md](README.md) | the landing page: the machine, the verified end state, the three findings that cost the most time |
> | [docs/01-hardware-and-build.md](docs/01-hardware-and-build.md) | the hardware, the two ESPs, why macOS boots on AMD at all |
> | [docs/02-opencore-configuration.md](docs/02-opencore-configuration.md) | the verified OpenCore configuration and the picker pitfalls |
> | [docs/03-gpu-nulmoth.md](docs/03-gpu-nulmoth.md) | the GPU story: the 5 MB display, the driver-off flag, the BAR ceiling |
> | [docs/04-wifi-realtek.md](docs/04-wifi-realtek.md) | the Wi-Fi story: the vendor stack, the wrong turn, the fix |
> | [docs/05-troubleshooting-log.md](docs/05-troubleshooting-log.md) | the chronological log, dead ends included |
> | [docs/06-tools-reference.md](docs/06-tools-reference.md) | every script, what it does and how to run it |
> | [docs/evidence/](docs/evidence/README.md) | OpenCore's own boot logs — the proof, straight off the ESP |
> | [docs/screenshots/](docs/screenshots/README.md) | 34 photographs of the actual debugging session |
> | [docs/releases/v1.0.0.md](docs/releases/v1.0.0.md) | the release notes for the published `v1.0.0` |
> | [PROJECT-HISTORY.md](PROJECT-HISTORY.md) | the full chronicle, minute by minute |
> | [**HANDOVER.md**](HANDOVER.md) | **the context summary** — the verified state, the rules, the tools and the dead ends, in one file |
> | [AGENTS.md](AGENTS.md) | the rules of the road for anyone (or any agent) working on this repo |

---

## 0. The build on one page

If you read nothing else, read this — and then **§3d**, the list of the
pitfalls that cost us the most time.

| # | Where | What | Guide |
|---|---|---|---|
| 1 | **Ryzen PC (Windows)** | copy the kit across, plug in the external drive | §3b step 1 |
| 2 | **Ryzen PC** | `preflight.bat` — a read-only fact + blocker report | §3b step 1 |
| 3 | **Ryzen PC** | BIOS: `Launch CSM` = Disabled, Secure Boot = Other OS, XHCI Hand-off on, SATA AHCI, Fast Boot off | §3 step 1 |
| 4 | **Ryzen PC** | map the USB ports (`Windows.exe`, **as Administrator**) | §3 step 2 |
| 5 | **Ryzen PC** | format the stick **FAT32** (Windows defaults to exFAT on big sticks) | §3b step 3 |
| 6 | **Ryzen PC** | run the **1401 app** as Administrator — it needs the internet once | §3b step 4 |
| 7 | **Ryzen PC** | `finish-efi.bat --wifi <letter>` — stages the map, the SSDT and the Wi-Fi driver, then validates the config | §3b step 5 |
| 8 | **any PC** | *(offline route only)* `make-offline-usb.bat` + `download-macos-files.bat` | §2b |
| 9 | **Ryzen PC** | boot the stick → install macOS onto the **internal 240 GB SSD** | §3c step 1 |
| 10 | **Ryzen PC** | copy the stick's `EFI` folder onto the internal drive | §3c step 2 |
| 11 | — | reboot **without** the stick | §3c step 3 |
| 12 | **macOS** | install the NVIDIA driver (the `1401-Mac` app or the NullMoth `install.sh`), then reboot | §3c step 4 |
| 13 | **macOS** | apply the `nullmoth-remove` rule → `NVRAM → Delete` | **§3d.2** |
| 14 | **macOS** | install the vendor Wi-Fi stack (`mcode-install-wlan.sh`), then join the network once in the app | **§3d.5**, **§3d.6** |
| 15 | **macOS** | unmount + fsck the ESP so OpenCore keeps logging | **§3d.9** |
| 16 | — | verify: GTX 1650 / 4 GB / Metal 3, and `en1` with an address | §3c step 5 |

**The two rules that matter most:** the **fallback stick stays GPU-free**
(§3d.1) and **`nullmoth-remove` goes into `NVRAM → Delete`** (§3d.2). Get those
two right and the rest is a build you can follow.

---

## 1. What's here

| Folder | File | Version | What it's for |
|---|---|---|---|
| `01-bootloader` | `OpenCore-1.0.8-RELEASE.zip` + extracted | **1.0.8** | The bootloader. The EFI you copy to the USB is in `X64/EFI` |
| | `OpenCore-1.0.8-DEBUG.zip` | 1.0.8 | Only if you need debug logs to diagnose a boot |
| | `SSDTs/SSDT-EC-USBX.aml` | — | AMD EC + USB power — a **fallback**: the 1401 app generates board-specific `SSDT-EC.aml` + `SSDT-USBX.aml`, which win. Never enable both pairs (§3.3) |
| `02-kexts/ready` | `Lilu.kext` | 1.7.2 | Foundation — must be first |
| | `VirtualSMC.kext` | 1.3.8 | SMC emulation (required for all Macs) |
| | `WhateverGreen.kext` | 1.7.1 | Graphics fixups |
| | `AppleALC.kext` | 1.9.8 | Audio — for your **ALC887** |
| | `RealtekRTL8111.kext` | 3.0.0 | Ethernet — for your **RTL8111H** |
| | `AMFIPass.kext` | 1.4.1 | **Required by the NVIDIA driver** |
| | `AppleMCEReporterDisabler.kext` | 1.0.0 | **Required on AMD** to avoid kernel panics |
| `02-kexts/optional-not-needed` | 6 kexts | — | Do **not** load these. See §5 |
| `03-amd-patches` | `patches-master.plist` | master | **AMD Vanilla kernel patches** — use this one |
| | `patches-beta.plist` | beta | Identical for your purposes; ignore |
| `04-usb` | `tool-windows/Windows-patched/Windows.exe` | 0.2+p | **Use this one** — patched USB mapper; remembers tested ports + checks for Administrator |
| | `tool-windows/Windows-patched.zip` | 0.2+p | Same, zipped — copy this to the Ryzen PC |
| | `kexts/USBToolBox.kext` | 1.2.0 | Must load **before** your port map |
| | `kexts/UTBDefault.kext` | 1.2.0 | Bootstrap only — lets all ports work *before* you map. **Remove it once `UTBMap.kext` is in place** |
| `05-gpu-nvidia` | `1401-Windows-2.7.2.zip` | 2.7.2 | **NVIDIA path.** Builds the installer from Windows *and* embeds the driver |
| | `nullmoth-nvidia-2.7.2.tar.gz` | 2.7.2 | The driver itself (also inside the 1401 zip) |
| | `1401-Mac-2.7.2.dmg` | 2.7.2 | Same app, for macOS (post-install) |
| `05-wifi` | `Wireless.USB.OC.Big.Sur.Adapter-V17.zip` | V17 | **Realtek RTL8188EU WiFi driver** — for your `0BDA:8179` dongle |
| | `kexts/RtWlanU.kext` | 1830.32.b27 | The kext that binds your dongle (personality `RTL8188EU_8179`) |
| | `kexts/RtWlanU1827.kext` | 1827.4.b36 | Sibling kext for the RTL8188CU / RTL8192CU family |
| | `StatusBarApp/` | V17 | **Realtek's utility — the kext alone cannot connect.** Staged onto the stick so the installer can use it |
| `06-tools` | `ProperTree-master/` | — | Plist editor — `ProperTree.bat` |
| | `GenSMBIOS-master/` | — | Generates SMBIOS serials — `GenSMBIOS.bat` |
| | `MountEFI-master/` | — | Mounts the EFI partition later |
| | `gibMacOS-master/` | — | Alternative macOS downloader |
| | **`preflight.bat`** / **`preflight.ps1`** | — | **⭐ Collect the facts while you still have Windows.** Read-only report on CPU, GPU, UEFI-vs-Legacy boot, disk/GPT layout, free & unallocated space, BitLocker, RAID/VMD, USB devices, Python, and kit-file integrity. Prints a BLOCKERS list. Run it first (§3b step 1) |
| | **`finish-efi.bat`** / **`finish-efi.py`** | — | **⭐ Stage + verify the USB stick EFI in one command.** Copies your USB map and SSDT onto the stick, adds them to `config.plist`, enforces the AMD/NVIDIA settings, runs `ocvalidate`, prints PASS/FAIL. Add `--wifi` to also install the Realtek RTL8188EU driver. Run it after the 1401 app (§3b step 5) |
| | **`seed-app-cache.bat`** | — | Copies a 1401 dependency cache into place so the app can run with **no internet** (§2b) |
| `07-macos-installer` | `com.apple.recovery.boot/` | **15.8 Sequoia** | The macOS installer itself — 844 MB, Apple-verified |
| `08-offline-installer` | `make-offline-usb.bat` + `UnPlugged-main/` | — | **⭐ Offline installer path** — lay the stick out as FAT32 + ExFAT, download macOS once on Windows, install with no network at all (§2b) |
| | `older-recovery/` | Monterey | The recovery image that can mount the payload partition |
| | `download-macos-files.bat` + `fetch-macos-payload.py` | — | Pulls macOS 15.8.3 (14.6 GB) from Apple onto the UNPLUGGED volume. Standard library only, no `pip install`, and it resumes an interrupted download |
| `SHA256SUMS.txt` | — | — | Verify any file with `sha256sum -c SHA256SUMS.txt` |

Two useful things hiding inside the OpenCore package:
- `Utilities/ocvalidate/ocvalidate.exe` — **runs on Windows**, validates your `config.plist`
- `Utilities/macrecovery/macrecovery.bat` — **runs on Windows**, downloads the macOS installer

---

## 2. The macOS installer (included — 844 MB)

`07-macos-installer/com.apple.recovery.boot/` contains:

| File | Size | What it is |
|---|---|---|
| `BaseSystem.dmg` | 844 MB | The macOS **15.8 Sequoia** recovery image |
| `BaseSystem.chunklist` | 3.3 KB | Apple's checksum list, already verified against the image |

Pulled from Apple's own servers with `macrecovery` using board-id `Mac-7BA5B2D9E42DDD94`
(= **iMacPro1,1**, which Apple serves as macOS 15.8). That is the last Sequoia release for that
model and the version the NVIDIA driver was tested on.

> **Checked against the SMBIOS the 1401 app actually chose.** The app picks
> **MacPro7,1** (Mac Pro 2019) for this machine — a dGPU-only Mac with no iGPU
> requirement, which is exactly right for an AMD box with an NVIDIA card. Apple's
> recovery service returns the **identical image** (`082-33203`) for iMacPro1,1 and
> MacPro7,1, so the recovery staged in the bundle is already the correct one for
> MacPro7,1. No mismatch, no extra download.

**Why 844 MB and not 13 GB?** This is a *recovery* installer, not a full offline installer.
It boots into the macOS installer, then pulls the remaining ~10 GB from Apple during installation.
That's the normal OpenCore workflow and it means **the target PC needs working Ethernet**
on your RTL8111H — which the included kext covers. This is also exactly why the USB port map
in §3.2 must be done before you start: you'll need to click through the installer.

**Copy it to the USB root** so the stick ends up looking like:
```
\EFI\
\com.apple.recovery.boot\    <- the whole folder
```

Not needed unless you want a different version: `01-bootloader\OpenCore-1.0.8-RELEASE\Utilities\macrecovery\macrecovery.bat`
re-downloads it, and the **1401 Windows app** can build the entire stick including macOS in one go.

> ### ⚠️ The Windows disk is going to be erased
>
> You've chosen to run **one OS at a time** — macOS replaces Windows on the same drive.
> That's the simplest layout and it avoids every dual-boot EFI headache, but it means:
>
> - **The drive is erased, and that is fine.** The macOS installer repartitions
>   the whole disk. You've confirmed nothing on it needs keeping, so there is no
>   backup step — just be aware it happens, and don't put anything on it later
>   that you haven't copied off.
> - **Ethernet is not optional.** The recovery installer downloads ~10 GB from Apple
>   over the network, so your **RTL8111H Ethernet must work** — the included
>   `RealtekRTL8111.kext` covers it, and it's one of the reasons the USB port map has
>   to be right before you start.
> - **Want a way back to Windows later?** Not needed — nothing on the disk is
>   worth keeping, and macOS is the only OS you want on this machine. (If that
>   ever changes, you would image the disk first with Macrium Reflect Free or
>   Clonezilla. It is not needed for this build.)

> ### ⚠️ You are on WiFi, and the installer *needs* the internet
>
> You said you don't use Ethernet — so this is the part that matters most.
>
> The Sequoia recovery image in this kit is only **844 MB**. The installer downloads
> the rest of macOS — roughly **10 GB** — from Apple **during the installation**.
> There is no way to skip that step, and no "offline" mode in the recovery installer.
>
> So the Realtek WiFi driver has to work **inside the installer**, not just in macOS
> afterwards. Two things make that possible, and `finish-efi.bat --wifi` stages both:
>
> - **`RtWlanU.kext` in the EFI.** OpenCore injects EFI kexts into the recovery
>   installer exactly as it does into macOS, so your dongle appears there.
> - **`StatusBarApp` on the stick root.** This is the part that is easy to miss:
>   **the kext alone makes the adapter visible but it cannot scan or connect.**
>   Realtek's own utility does the connecting. `finish-efi.bat --wifi` puts it on the
>   stick so the installer's Terminal can launch it.
>
> **If the WiFi won't connect inside the installer**, you have three fallbacks that
> cost nothing:
>
> 1. **Phone hotspot over WiFi.** Turn on Personal Hotspot / Hotspot on your phone
>    and let the Mac's dongle join *that* network. It is the same path you'll use
>    every day, so if it works there it will work everywhere.
> 2. **Phone over USB.** iPhone: Personal Hotspot + a USB cable — macOS shows it as
>    a USB Ethernet device and it works in the installer with no kext at all (your
>    USB map is already done, which matters on macOS 11.3 and later). Android:
>    `HoRNDIS.kext`, which is designed to work in the recovery environment.
> 3. **Build an offline installer.** The *UnPlugged* project turns the
>    `gibMacOS-master` tool in this kit into a full offline macOS installer, built on
>    **Windows** — where your WiFi works perfectly. Then the macOS install needs no
>    network at all.
>
> **One more thing worth knowing:** your Ethernet port (RTL8111H) works today and is
> the single most reliable way through the install. If a cable and a router port are
> anywhere near you, keep them as a backup even if you don't use Ethernet day to day.
> It costs nothing and it can save the whole evening.


---

## 2b. Offline installer — the path you want (no network during the install)

Because you are on WiFi, this is the **recommended** way to install: macOS is
downloaded **once, on Windows**, where your WiFi works perfectly, and the installer
then uses the local copy instead of the network.

**You need a 32 GB USB drive** (16 GB is not enough — the payload alone is 15.7 GB).
**Your 1 TB external HDD is ideal** — and is also what the 1401 app will use as the
installer carrier.

> **Two things the 1401 app will tell you about a 1 TB drive:**
> 1. It refuses any disk **over 256 GiB** unless you confirm — its message reads
>    *"is larger than any USB stick 1401 expects - confirm it is not a backup drive"*.
>    Say yes. (Nothing on the drive needs keeping — the preflight found it empty.)
> 2. It writes its own **16 GiB FAT32** partition (Windows cannot format FAT32 above
>    32 GiB) and leaves the rest of the disk free — which is exactly where the
>    offline payload goes.
>
> **Plug the drive into a BLUE USB 3.1 port**, not a black USB 2.0 one. Copying
> 14.6 GB over USB 2.0 takes hours; over USB 3.x it takes minutes.
>
> Your drive — a **TOSHIBA MQ01ABD100** (a 2.5" SATA HDD in a USB enclosure) —
> reports **BusType USB** and attaches to a **USB 3.x root hub via UAS**, so the
> 1401 app will accept it and transfers run at USB 3.x speed. It is a **spinning
> disk**, though, so it is slow *as a filesystem* — which is exactly why macOS
> itself goes on the internal SSD and this drive is only the installer carrier.

### The plan (confirmed)

| | |
|---|---|
| **Internal 240 GB SSD** (WD Green, in the Ryzen PC) | **The Hackintosh lives here.** macOS is installed to it and Windows is erased from it. |
| **1 TB external HDD** (TOSHIBA, USB 3.x) | **The installer carrier, and then a storage drive.** It carries the macOS installer and the offline payload; after the install its remaining ~910 GB is usable as extra storage from macOS (and from Windows). |

**macOS is never installed on the 1 TB HDD** — it is only the medium the installer
runs from, and afterwards a data drive.

The installer cannot install macOS onto the disk it is running from — which is exactly
why the installer lives on the HDD and macOS goes on the internal SSD. It also means
macOS runs on the fast internal SSD instead of a spinning external disk.

**After the install you get 240 GB of fast macOS plus ~910 GB of extra storage** on the
HDD's ExFAT partition — which solves the storage squeeze without running the OS itself
off a slow USB disk.

### The steps — and the order the 1401 app forces on us

The 1401 app **erases the whole drive** when it writes to it. So everything has to
happen in this order, and steps 3–4 can happen on **any** machine:

| # | Where | What |
|---|---|---|
| 1 | **Ryzen PC** | The **1401 app** → picks the 1 TB drive, writes the EFI + recovery to it. Confirm the "larger than any USB stick" warning (after backing the drive up). |
| 2 | **Ryzen PC** | `finish-efi.bat --wifi <letter>` — USB map, SSDT, Realtek WiFi driver |
| 3 | **any PC** | `make-offline-usb.bat <disk>` — two partitions, older recovery, StatusBarApp carried over |
| 4 | **any PC** | `download-macos-files.bat` — macOS 15.8.3 (14.6 GB) onto the `UNPLUGGED` volume. Standard library only, **resumes** if the connection drops, and checks every file against Apple's own `Content-Length` — so a half-downloaded file can never be mistaken for a complete one |
| 5 | **Ryzen PC** | Boot the drive → recovery → Terminal → `/Volumes/UNPLUGGED/UnPlugged.command` |

> **Where the WiFi driver gets added.** `finish-efi.bat --wifi` adds `RtWlanU.kext` /
> `RtWlanU1827.kext` to `EFI\OC\Kexts`, adds their `Kernel → Add` entries, and raises
> `csr-active-config` to the union value **0x0A77** (0x0A43 for the NVIDIA driver |
> 0x77 for the WiFi driver). **Run it on the drive, wherever the drive is** — the
> EFI folder is what ends up on the internal SSD, so doing it once on the finished
> drive is enough, and the config the 1401 app generated stays untouched (the tool
> only adds entries; it never regenerates the SMBIOS or the core-count patch).

**Steps 1 and 2 must happen on the Ryzen PC** — the app probes the machine it runs on
to build the SMBIOS profile and the core-count patch, so it cannot be built anywhere
else.

> **What the app leaves on the stick** (verified on this machine):
> ```
> 1401 (D:)
>   ├─ com.apple.recovery.boot\    the Sequoia recovery (Apple-verified)
>   ├─ EFI\                        the OpenCore EFI it built
>   └─ NullMoth\                   the NVIDIA driver payload, for installing
>                                  into macOS after the system is up
> ```
> The app **erases and reformats the drive**, so its letter changes — it was `E:`
> before the app ran and `D:` after. Always check the letter fresh.
>
> `make-offline-usb` repartitions the drive, so it now **saves and restores
> everything at the stick root** — `NullMoth\` included, so the NVIDIA driver
> payload survives.
>
> > **Keep this drive GPU-free.** It is the fallback that always boots. Its
> > OpenCore must carry the dormant boot-args (`nv_disable=1 -nvoff`, no `nvfb=1`)
> > and nothing else — the 1401 app rewrites every OpenCore it finds, so a GPU
> > experiment here can freeze the machine at `EXITBS:START`. All GPU work goes
> > on the internal SSD. See §3d.1 and §3d.3.

**Steps 3 and 4 can happen on any PC.** That is the whole point of the offline
installer: download the 14.6 GB macOS payload on a machine with a good connection
(this laptop, for instance), then carry the finished drive to the Ryzen PC.

To do all three Windows-side steps in one command on the Ryzen PC:

```
cd <the kit folder>\08-offline-installer
prepare-offline-stick.bat 2          <- 2 = your external drive's disk number
```

It resolves the disk number to a drive letter and chains steps 2, 3 and 4.

**If the payload was downloaded somewhere else**, copy it onto the drive in step 3
instead of downloading it again:

```
make-offline-usb.bat 2 -PayloadFolder C:\path\to\macos-payload
```

To find the disk number: `diskmgmt.msc` → right-click your drive at the bottom →
*Properties* → *"Disk N"*.

**4. Boot it and run UnPlugged** — boot the external drive from the Ryzen PC, get into
the macOS recovery environment, open **Utilities → Terminal**, and run:

```
/Volumes/UNPLUGGED/UnPlugged.command
```

It expands `InstallAssistant.pkg`, builds the full *"Install macOS Sequoia.app"* and
launches it. **Leave the Terminal open.** The installer now uses the local payload —
**no internet needed**.

**When the installer asks where to put macOS, pick the 240 GB WD Green (the internal
SSD) — NOT the 1 TB drive you are booting from.** Use **"Erase All Content and
Settings"** (§3c), which wipes Windows, and let it install.

### What still needs the internet — and what does not

Short answer: **the macOS installation itself needs no network at all.** The payload is
on the drive, so the installer never has to fetch anything.

| Step | Internet? |
|---|---|
| Running the **1401 app** | **Yes** — it downloads the AMD kernel patches, the SMBIOS data and the NullMoth driver |
| **`download-macos-files.bat`** (15.7 GB) | **Yes** — this is the one big download, and it happens on **Windows**, before the install |
| Booting the recovery environment | No |
| **Running UnPlugged and installing macOS** | **No** — the payload is local |
| The **NullMoth driver** | No — already staged in the EFI |
| The first boot after install | No (skip the Setup Assistant — below) |
| Software Update, App Store, iCloud, Find My | **Yes** — these will not work offline |

So: **everything that needs the internet happens on the Windows side, before you
install.** After that the machine is self-contained.

Your TP-Link dongle works in **Windows** with its own native Realtek driver, so the
15.7 GB download can be done right there on the Ryzen PC. If you would rather that
machine never touch the internet at all, run `download-macos-files.bat` on another
computer and copy the resulting `UNPLUGGED` folder over.

**Skipping the Setup Assistant on first boot** (otherwise it blocks on "not connected
to the internet"). After the install and first reboot, open **Utilities → Terminal**
in the recovery environment and run:

```
touch /var/db/.AppleSetupDone
```

Then reboot into macOS. You land straight at the desktop instead of the Setup
Assistant, and macOS works fine offline — it will simply show "not connected to the
internet" in places, and Software Update / the App Store / iCloud will not work.

### Can the whole thing be done offline? — nearly yes

The honest answer: **everything except two downloads can be done with no network at
all**, and both of those can be moved to a machine with a good connection.

**1. The 1401 app needs the network once — and only once.** The app keeps a
**dependency cache** and skips a download whenever the cached file's SHA-256 matches
what it expects. On Windows that cache lives at:

```
%LOCALAPPDATA%\NullMoth\1401\OCK_Files
```

It holds OpenCore, the kexts, the AMD patch file, OcBinaryData and the SMBIOS list —
roughly **1 GB the first time**, and **nothing after that**. Its own output says
*"Latest version of X already downloaded"* when the cache is good.

To make even the first run offline, copy that cache folder from a machine where the
app has already run and seed it here:

```
cd <the kit folder>\06-tools
seed-app-cache.bat <folder containing history.json>
```

The app also accepts a **local recovery image** instead of downloading its own
(844 MB) — the kit already has the matching `BaseSystem.dmg` + `BaseSystem.chunklist`
in `07-macos-installer\com.apple.recovery.boot\`, and the app verifies it against
Apple's signed chunklist exactly like a download.

**2. The 15.7 GB macOS payload can be fetched anywhere.** This is the download that
actually matters on a flaky link, and it is the one worth moving. Two ways:

- Run `download-macos-files.bat` on the Ryzen PC over WiFi (Windows has a working
  native driver for your dongle), or
- **Better: prepare the whole drive on a machine with a good connection.** The kit
  and the scripts work on any Windows PC — plug the 1 TB HDD into another machine
  (a laptop, a friend's PC), run `make-offline-usb.bat` and
  `download-macos-files.bat` there, then carry the finished drive to the Ryzen PC.
  The 15.7 GB then crosses no network at all.

**3. After that, the machine is fully self-contained.** The macOS install, the
first boot, the NVIDIA driver and the OpenCore EFI are all local. Only Software
Update, the App Store, iCloud and Find My want a network, and those you can get
later from a phone hotspot.

### If it does not go to plan

| Symptom | Fix |
|---|---|
| `UNPLUGGED` is not listed in UnPlugged | The recovery could not mount ExFAT. Re-run `make-offline-usb.bat` **without** `-KeepCurrentRecovery` so the older recovery is used. |
| UnPlugged cannot find `InstallAssistant.pkg` | Check the download landed in `%UNPLUGGED%\gibMacOS\`. |
| "This version of macOS is not authorized" | A Beta/Apple-Silicon build was downloaded. Re-run `download-macos-files.bat` (it uses `-c publicrelease`). |
| The installer still tries to download | UnPlugged did not finish building the app — re-run it and read its task list. |
| Anything else | Fall back to §2's ladder: phone hotspot → phone-over-USB tethering → Ethernet. |

Full detail, including UnPlugged's own documentation, is in
`08-offline-installer\README.md`.

---

## 3. Build order

Do these **in this order**. Step 2 is the one that killed your last attempt.

1. **BIOS.** Reboot, `Del` to enter BIOS Setup, then **`F7`** to switch from EZ Mode to
   Advanced Mode (or click *Advanced Mode (F7)* in the lower-left of the EZ screen).

   > ### ⚠️ Your board: `Above 4G Decoding` is NOT there — and that's OK
   >
   > You found `Advanced → PCI Subsystem Settings` and the only option is
   > **`SR-IOV Support`**. That is correct and expected for the **A320 chipset** —
   > the A320 is a PCIe 2.0-era chipset and ASUS does not expose the Above 4G
   > option on it. (The A320I-K shows the same single-option menu in the wild.)
   >
   > **This does not kill the GTX 1650 plan.** Dortania's own AMD guide says it
   > explicitly:
   >
   > *"Above 4G Decoding (This must be on, **if you can't find the option then add
   > `npci=0x3000` to boot-args**. Do not have both this option and npci enabled
   > at the same time.)"*
   >
   > And the **1401 app handles this for you** — see §6. It detects the missing
   > option, adds `npci=0x3000`, and has a self-repair loop that escalates
   > `npci=0x2000` → `npci=0x3000` automatically if the first boot still stops at
   > PCI configuration.
   >
   > **✅ Already tested — this is now settled.** You disabled `Launch CSM`,
   > saved, re-entered the BIOS, and **no Above 4G option appeared**. That is the
   > expected and final answer for this board: **the A320 chipset does not expose
   > it, even with CSM off.** ASUS started exposing Above 4G Decoding on the B450
   > and later; the A320 sits below that line. There is nothing left to find in
   > the BIOS — stop looking, and let the 1401 app use `npci=0x3000` (§6).
   >
   > One consequence to know about: because `Above 4G Decoding` was never
   > available, the only way this GPU can get a BAR window above 4 GB is the
   > `npci=0x3000` boot-argument. If the first boot stalls at
   > *"[PCI configuration begin]"*, that is this, and the app repairs it on the
   > next run (§6).

   > ### Exactly where CSM is
   >
   > ```
   > Del                        → BIOS Setup (EZ Mode appears)
   > F7                         → Advanced Mode  (top bar: My Favorites | Main |
   >                                Ai Tweaker | Advanced | Monitor | Boot | Tool | Exit)
   > Click "Boot"               → the Boot tab
   > Click "CSM (Compatibility Support Module)"  → submenu opens
   > "Launch CSM"               → set to Disabled
   > ```
   >
   > `Launch CSM` is the **first item** in the CSM submenu, with the dropdown
   > defaulting to `[Enabled]`. Switch it to `[Disabled]` and press `F10`.
   >
   > **What disappears when you do:** `Boot Device Control`, `Boot from Network
   > Devices`, `Boot from Storage Devices` and `Boot from PCI-E/PCI Expansion
   > Devices` only exist while `Launch CSM` is `[Enabled]`. They vanish
   > afterwards — that's expected, not a problem. (You want
   > `Boot Device Control = UEFI only` semantics anyway, which is what
   > `Disabled` gives you.)
   >
   > **You can also set `Boot Device Control = UEFI only`** while CSM is still
   > enabled, as a fallback if disabling CSM breaks your Windows boot.
   >
   > **Good news for you:** the manual's restriction — *"Launch CSM will be set
   > to [Disabled] and cannot be configured when using the integrated graphics"* —
   > **does not apply**. Your Ryzen 5 1600 has **no integrated graphics**
   > (it's a 65W, 6-core/12-thread part with Graphics: None), so `Launch CSM` is
   > freely configurable on your board.
   >
   > While you're in the `Boot` tab, also check:
   > - `Boot → Boot Configuration → Fast Boot` = **Disabled** (it can skip USB
   >   setup so the PC never sees the stick)
   > - `Boot → Secure Boot → OS Type` = **Other OS**
   >
   > And if you want to reach the setting faster next time: the BIOS has a
   > **search box** (bottom-right, *"Search on FAQ"*) and **hot keys** (`F7`
   > Advanced Mode, `F3` My Favorites, `F6` Q-Fan). You can also jump to a
   > specific tab with the mouse.

   Full list:

   | Menu path | Setting | Value |
   |---|---|---|
   | `Boot → CSM` | `Launch CSM` | **Disabled** ✅ *(already done — CSM items now gone from the Boot tab)* |
   | `Advanced → PCI Subsystem Settings` | `Above 4G Decoding` | **Does not exist on this board** — tested, use `npci=0x3000` (§6) |
   | `Advanced → PCI Subsystem Settings` | `SR-IOV Support` | leave as is |
   | `Advanced → PCI Subsystem Settings` | `Re-Size BAR Support` | **Not present either** — and correct: Resizable BAR needs Zen 2+, and Zen 1 (Ryzen 5 1600) has no support |
   | `Boot → Secure Boot` | `OS Type` | **Other OS** |
   | `Advanced → AMD CBS` | `Power Supply Idle Control` | **Typical Current Idle** |
   | `Advanced → AMD fTPM` / Trusted Computing | — | **Disabled** |
   | `Advanced → USB Configuration` | `XHCI Hand-off` | **Enabled** |
   | `Advanced → SATA Configuration` | `SATA Mode Selection` | **AHCI** |
   | `Boot → Boot Configuration` | `Fast Boot` | **Disabled** |

   **Save and exit** (`F10`). Changing CSM may reset other options, so re-check
   `XHCI Hand-off` and `SATA Mode` afterwards.

   **Windows must be UEFI/GPT for CSM to be disableable.** If Windows won't boot
   after this, your install is Legacy/MBR — convert it (`mbr2gpt /convert`) before
   retrying, or leave CSM on and use `npci=0x3000` only.

2. **Map your USB ports** — run `04-usb\tool-windows\Windows-patched\Windows.exe`:
   ```
   D   discover all ports
   S   select the ones you'll actually use  (stay under 15 per controller)
   K   build the kext
   ```
   You get `UTBMap.kext`. Troubleshoot first with `UTBDefault.kext` if you like, but the real
   map is what fixes your dead mouse/keyboard.

   > **Use the patched build in `Windows-patched\`, not `dist\Windows.exe`.** The upstream
   > 0.2 tool forgets ports you have already tested — it only selects ports with a device
   > plugged in *at that instant*, so unplugging your stick drops the port from the map, and
   > the stale `selected` flag it saves to `usb.json` keeps it dropped on the next run. The
   > patched build adds a persistent "ever populated" flag per port, so **you plug a device
   > into each port once, then move on — nothing has to stay plugged in.** Ports you have
   > already tested show up in **cyan** when empty. See
   > `04-usb\tool-windows\Windows-patched\README.md` for the full list of fixes.

   **Run it on the Ryzen PC itself, as Administrator.** The tool queries the live system's
   USB device tree through WMI, so it maps whatever machine it runs on — running it on a
   different PC produces a map for that PC. `usbdump.exe` is declared `asInvoker` and will
   not self-elevate; without Administrator the ACPI-path and driver-key queries come back
   empty and ports show up as "Unknown Device".

   Right-click `Windows.exe` → **Run as administrator**. The patched build checks this
   itself and shows it on the menu:
   ```
   Running as: Administrator                          <- green, good
   Running as: Standard user (NOT elevated)           <- red, bad
   WARNING: Right-click Windows.exe and choose
   'Run as administrator', otherwise USB device
   names and ACPI paths will be missing from the map.
   ```
   The same warning reappears on the Port Discovery screen. **If you see the red warning,
   fix it before mapping** — an unelevated run produces a quietly broken map rather than
   an error.

   Full menu:
   ```
   Top level:      D  Discover Ports
                   S  Select Ports and Build Kext
                   C  Change Settings
                   Q  Quit

   In "Select":    K  Build UTBMap.kext (requires USBToolBox.kext)
                   A  Select All
                   N  Select None
                   P  Enable All Populated Ports
                   D  Disable All Empty Ports
                   T  Show Types
                   B  Back
   ```

   **During discovery, plug a USB device into each physical port one at a time** and wait for
   the listing to show it before unplugging and moving to the next port. On Windows one device
   per USB 3 port is enough — the tool binds the USB 2 companion automatically. This is the
   step that makes the map correct rather than guessed.

   With the patched build you do **not** have to keep anything plugged in: once a port has
   been tested it stays marked (cyan when empty) and stays in the map. Test the rear ports
   you want to keep and skip the damaged front ones entirely.

   **Leave `Change Settings` alone.** The default (`Use Native Classes` off) builds
   `UTBMap.kext`, which is what this kit is set up for. Turning it on builds `USBMap.kext`
   instead, using Apple's own `AppleUSBHostMergeProperties` — then you would not need
   `USBToolBox.kext` at all, and the rest of these instructions would not apply.

   Output lands next to the executable: `04-usb\tool-windows\Windows-patched\UTBMap.kext`.

3. **Build the EFI** on a FAT32 USB stick:
   - Copy `01-bootloader/OpenCore-1.0.8-RELEASE/X64/EFI` → `\EFI` on the stick
   - Copy everything in `02-kexts/ready/*.kext` → `\EFI\OC\Kexts\`
   - Copy `04-usb/kexts/USBToolBox.kext` and `04-usb/kexts/UTBMap.kext` → `\EFI\OC\Kexts\`
   - **Do NOT copy `04-usb/kexts/UTBDefault.kext`** — see below
   - Copy `01-bootloader/SSDTs/SSDT-EC-USBX.aml` → `\EFI\OC\ACPI\` ← **fallback only; the app's own EC/USBX tables win (§3.3)**
   - Start from `Docs/Sample.plist`

   `UTBDefault.kext` is a bootstrap injector that makes every port work *before* you have a
   real map. Once `UTBMap.kext` exists it does nothing useful and can conflict with it, so
   upstream's own instructions say to remove it. Keep it on the stick only for an early
   troubleshooting boot where you have no map yet; take it out as soon as `UTBMap.kext` is in
   place.

   **Your map is already generated and staged at `04-usb/kexts/UTBMap.kext`.** It covers your
   6 rear ports:

   | Controller | Ports | What |
   |---|---|---|
   | `XHC0` (CPU) | `HS01`–`HS04` + `SS01`–`SS04` | the 4 rear blue USB 3.1 Gen 1 ports, each as an HS/SS pair |
   | `PTXH` (chipset) | `HS01`, `HS02` | the 2 rear black USB 2.0 ports |

   The front-panel ports are excluded — your front USB cable is damaged, so they were never
   mapped and are correctly absent. Both controllers are well under macOS's 15-port limit.

   `UTBMap.kext` declares a dependency on `USBToolBox.kext` (v1.0.0); the kit ships 1.2.0,
   so **both** kexts must be present in the EFI.

   **The ACPI tables on AMD — and why the app's own ones win.** On AMD the embedded
   controller and the USBX device both have to exist for macOS to drive them, and
   Dortania's generic answer is `SSDT-EC-USBX.aml` (it ships in this kit at
   `01-bootloader/SSDTs/`, with the decompiled `.dsl` beside it).

   **But the 1401 app generates better ones.** It reads this machine's own DSDT and
   produces `SSDT-EC.aml` and `SSDT-USBX.aml` for the exact device paths this board
   uses — on the A320M-K it generated `\_SB.PCI0.SBRG.EC` (the AMD southbridge) and
   `\_SB.USBX`. OpenCore's generic table instead puts the EC at `\_SB.PCI0.LPCB.EC`
   — a path this board does not have — **and it defines `\_SB.USBX` a second time**.
   Loading both pairs is a genuine conflict.

   **The rule: one EC table and one USBX table, never both pairs.** The app's
   generated pair is the accurate one, so `finish-efi` disables the generic table
   when it finds the app's pair already enabled, and only adds the generic table
   when the config has neither. It verifies this afterwards and **fails the run** if
   the config would end up with both.

   | Pair | When to use |
   |---|---|
   | `SSDT-EC.aml` + `SSDT-USBX.aml` (the app's, board-specific) | **preferred** — always right for this board |
   | `SSDT-EC-USBX.aml` (OpenCore's generic) | only if the app produced no EC/USBX tables of its own |

   Do **not** add a `DSDT.aml` entry — your firmware already provides it.

   You do **not** need `SSDT-CPUR` (that one is only for B550/A520 boards; yours is an
   A320).

4. **Merge the AMD patches.** Open `Docs/Sample.plist` and `03-amd-patches/patches-master.plist`
   in ProperTree. Delete `Kernel → Patch` from the sample, paste in the whole `Kernel → Patch`
   array from the AMD file.

5. **Set the core count.** Find the four `algrey | Force cpuid_cores_per_package` entries.
   Your 1600 has **6 physical cores → hex `06`**:
   ```
   B8 00 0000 0000  ->  B8 06 0000 0000
   BA 00 0000 0000  ->  BA 06 0000 0000
   BA 00 0000 0090  ->  BA 06 0000 0090
   BA 00 0000 00    ->  BA 06 0000 00
   ```

6. **Pick the right PAT patch.** There are several `_mtrr_update_action | Fix PAT` entries.
   For **macOS 15 Sequoia / 26 Tahoe**, enable exactly one of the `15.0+` variants
   (`Algrey / Zormeister` or `Shaneee / Zormeister`) and set **`Enabled = false`** on every
   `10.13+` variant. Enabling both breaks HDMI/DP audio and can cause boot failure.

7. **Kexts in `Kernel → Add`**, in this exact order:
   ```
   Lilu.kext
   VirtualSMC.kext
   WhateverGreen.kext
   AppleALC.kext
   RealtekRTL8111.kext
   USBToolBox.kext        <- must precede UTBMap
   UTBMap.kext
   AppleMCEReporterDisabler.kext
   AMFIPass.kext          <- NVIDIA path only
   ```

   For the two USB kexts, fill `Kernel → Add` like this:

   | | BundlePath | ExecutablePath | PlistPath |
   |---|---|---|---|
   | 1 | `USBToolBox.kext` | `\EFI\OC\Kexts\USBToolBox.kext\Contents\MacOS\USBToolBox` | `\EFI\OC\Kexts\USBToolBox.kext\Contents\Info.plist` |
   | 2 | `UTBMap.kext` | *(leave empty — it has no binary)* | `\EFI\OC\Kexts\UTBMap.kext\Contents\Info.plist` |

   Set `Enabled = true` on both, and `Arch = x86_64` / `MaxKernel`/`MinKernel` left as
   default. The order matters: `USBToolBox.kext` must load before `UTBMap.kext`.

   > **OpenCore 1.0.8 note — `Kernel → Add` is an ARRAY, not a dictionary.**
   > In 1.0.8 `ACPI → Add`, `Kernel → Add` and `Kernel → Block` are stored as plist
   > **arrays** of entries (the 1401 app writes them that way too), and `ocvalidate`
   > **rejects** the old dictionary form with a confusing *"No type match for Add"*
   > message. If you hand-edit in ProperTree, make sure the section is an array
   > (`[0]`, `[1]`, … in ProperTree's sidebar), not a dict.
   >
   > `DeviceProperties → Add` and `NVRAM → Add` are still dictionaries — those are
   > keyed by device path and by GUID respectively.

8. **Quirks — `Kernel → Quirks`:**

   | Quirk | Value | Why |
   |---|---|---|
   | `ProvideCurrentCpuInfo` | **true** | Gives the kernel the right CPU frequency values for AMD |
   | `PanicNoKextDump` | **true** | Dortania's AMD requirement |
   | `PowerTimeoutKernelPanic` | **true** | Dortania's AMD requirement |
   | `DisableLinkeditJettison` | **true** | Dortania's AMD requirement |
   | `XhciPortLimit` | **false** | You have a real map now; the patch is broken on 11.3+ |
   | `DisableIoMapper` | **false / leave off** | AMD has no VT-d or DMAR — Dortania: *"irrelevant"* |
   | `DisableIoMapperMapping` | **false / leave off** | Same — not needed on AMD |
   | `ResizeAppleGpuBars` | `0` | Only if Resizable BAR is on in BIOS (it isn't — Zen 1) |

   **And one setting that is NOT a quirk:** `DummyPowerManagement` lives under
   **`Kernel → Emulate`**, not `Kernel → Quirks`. Set it to **true** there — Dortania:
   *"required for all AMD CPU based systems as there's no native power management."*

   > **OpenCore 1.0.8 only.** Two names that older guides mention do **not** exist in
   > this version and `ocvalidate` will reject them: `ProvideCurrentGpuInfo` (it is
   > `ProvideCurrentCpuInfo` now) and `DummyPowerManagement` as a *quirk* (it is under
   > `Emulate`). Same for the four old `ACPI → Add` checkboxes — an `ACPI → Add` entry
   > in 1.0.8 has exactly three fields: `Comment`, `Enabled`, `Path`.

9. **UEFI → Drivers:** trim the Sample's 10 drivers down to just these three —
   `OpenRuntime.efi`, `OpenVariableRuntimeDxe.efi`, `HfsPlus.efi`. The `Virtio*` drivers are
   for virtual machines and `OpenCanopy.efi` is a GUI theme; none are needed here. The `.efi`
   files can stay in `EFI\OC\Drivers` — only the `config.plist` list matters.

10. **SMBIOS:** the 1401 app picks **MacPro7,1** (Mac Pro 2019) — a discrete-GPU Mac
    with no iGPU requirement, which is the right model for this AMD + NVIDIA box. If you
    ever build a config by hand instead, run `06-tools\GenSMBIOS-master\GenSMBIOS.bat`
    → `MacPro7,1` and fill in `PlatformInfo → Generic` (SystemSerialNumber, MLB,
    SystemUUID, ROM).
    `Misc → Security → SecureBootModel` = **Disabled**.

11. **Validate:** `Utilities\ocvalidate\ocvalidate.exe` on your `config.plist`. Fix every error
    before booting. It will also catch a wrong `config.plist` schema — run it, don't skip it.

12. **Audio:** set the layout ID in **`boot-args`**, not in `DeviceProperties`.
    Dortania's AMD guide is explicit: set the layout ID via boot-args and **delete all the
    `PciRoot(...)` entries from `DeviceProperties → Add`** (the Sample ships one for a
    different board path). So:
    - `NVRAM → 4D1EDE05-38C7-4A6A-9CC6-4BCCA8B38C14 → boot-args` → add `alcid=13`
    - `DeviceProperties → Add` → **delete every entry** (the Sample has a `PciRoot(0x0)/Pci(0x1b,0x0)`
      entry with `layout-id` for a *different* HDEF path — on your A320M-K that path is wrong and
      will simply be ignored, but it is cleaner to remove it)

    For **ALC887** try `alcid=13` first, then **1**, **2**, **3**, **11**, **17**, **18**, **20**,
    **40**, **99**. `13` is the most common working value for ALC887 on desktop boards.

---

## 3b. What is still left to do

Everything above is a manual step. With **Path A (GTX 1650) chosen**, the 1401 app builds
most of this for you — but the BIOS check and the final verification are still yours.

**Do these in order on the Ryzen PC:**

- [ ] **1. Preflight — collect the facts first, while Windows still works.**
      **No backup step is needed** — you have confirmed nothing on the Ryzen PC
      needs keeping, and the macOS installer erases the Windows disk anyway (§2).
      The same goes for the external drive: it is erased by the 1401 app, and it
      is empty.

      Then **plug in the external drive you want to use** (the 1 TB HDD), copy the kit
      folder to the Ryzen PC, and run:

      ```
      cd <the kit folder>\06-tools
      preflight.bat
      ```

      It now includes a **"USB / EXTERNAL DRIVES"** section that tells you whether the
      1401 app will accept your drive, its disk number, and — importantly — **whether
      it already has data on it that would be erased**.
      (On the Ryzen PC the kit lives at `%USERPROFILE%\Downloads\hackintosh-amd`.)
      It only *reads* state — it changes nothing. It reports your CPU/core count,
      GPU, whether Windows boots UEFI or Legacy, every disk's partition style
      (GPT/MBR) and free/unallocated space, **BitLocker status**, whether a
      RAID/VMD controller is active, the attached USB devices, whether Python 3
      is installed, and it **verifies all 38 kit files against `SHA256SUMS.txt`**
      so you know the copy across was clean.

      It writes everything to `preflight-report.txt` and prints a **BLOCKERS**
      list. Those blockers are exactly the things the 1401 app refuses to build
      over (BitLocker on, Windows on MBR, RAID storage) — finding them now
      costs you nothing, finding them after a failed build costs an evening.

- [ ] **2. BIOS (§3.1)** — `Boot → CSM → Launch CSM` = **Disabled** ✅ *already done, and
      re-checked: `Above 4G Decoding` does not appear even with CSM off, which is the
      final expected answer for the A320 chipset — the 1401 app covers it with
      `npci=0x3000` (§6).* Still to do in the same BIOS visit: Secure Boot → Other OS,
      XHCI Hand-off on, SATA AHCI, Fast Boot off.
- [ ] **3. Format a FAT32 USB stick** (8 GB minimum, 16 GB better) — Windows' format
      dialog defaults to exFAT on large sticks; pick **FAT32** explicitly.
- [ ] **4. Run the 1401 app** (`05-gpu-nvidia\1401-Windows-2.7.2.zip` → extract →
      `1401.exe`) **as Administrator**, with internet access. It fetches the AMD patches,
      generates your SMBIOS, writes `config.plist` and lays out the whole stick including
      the macOS installer. See §6 for exactly what it sets and what to check afterwards.

  > **The app's five options — tick only one.**
  >
  > | Option | Tick? | Why |
  > |---|---|---|
  > | **Use my own USB port map (UTBMap.kext)** | ✅ **YES** | Browse to `04-usb\kexts\UTBMap.kext`. It puts your real port map in the EFI as the app writes it. (`finish-efi` re-adds it anyway and removes `UTBDefault` — the app's own rules warn that **both** maps loaded together crash at startup with *"element modified after free"*.) |
  > | Include experimental drivers | ❌ no | They are for AMD RDNA 4 display (RX 9070/9060), MediaTek Wi-Fi, and Realtek *PCIe* cards. You have an NVIDIA GPU and a Realtek **USB** dongle — none apply. The app's own help says *"off by default, unproven"* and that it can *"cost the machine its network, its power behaviour or its boot"*. |
  > | AMD boards: keep iMessage / startup-disk across restarts (emulated NVRAM) | ❌ no | Genuinely useful, but it is opt-in and *"not yet proven through testers"*. It adds `OpenVariableRuntimeDxe.efi` and a permissive NVRAM schema so macOS's saved variables go to `nvram.plist`. Nothing in this build needs it — you can rebuild with it on later if you want iMessage. |
  > | Install macOS on an external drive | ❌ no | This is about where macOS is *installed*. Yours goes on the **internal 240 GB SSD**. (You are booting the *installer* from an external drive — different thing.) |
  > | Make a new serial number for this Mac | ❌ no | The app already generates a serial, board serial, UUID and ROM, and **carries them over between rebuilds** — which is what you want. This option deliberately rolls a *different* Mac identity, and you would have to sign in to iCloud again. Only for the rare case where Apple rejects the serial (*"this Mac belongs to an organization"*). |
  >
  > The A320M-K is not in the app's known-machines table (only an A620M-E and a ROG
  > X670E are), so the app applies no special board settings automatically.

- [ ] **5. Finish and verify the EFI** — one command does the copying, the config
      edits and the validation:
      ```
      cd <the kit folder>\06-tools
      finish-efi.bat D:            <- replace D: with your USB stick's letter
      ```
      It copies `USBToolBox.kext` + `UTBMap.kext` into `\EFI\OC\Kexts\`, copies
      `SSDT-EC-USBX.aml` into `\EFI\OC\ACPI\`, adds all three entries to the
      generated `config.plist` (with `USBToolBox.kext` **before** `UTBMap.kext` and
      `UTBMap.kext`'s `ExecutablePath` **empty**), enforces the settings the AMD
      platform and the NVIDIA driver need, then runs `ocvalidate.exe` and prints a
      PASS / FAIL / WARN report. It backs up `config.plist` to `config.plist.bak`
      first, and it never overwrites a kext the 1401 app already installed.

      **Only boot when the tool prints "All checks passed."**

      *If the copy on the Ryzen PC is an older build*, the `--wifi` flag will be
      ignored (the report will show `csr-active-config = 0xA43` and no WiFi kext
      lines). That is harmless — the WiFi driver can be added later with the same
      command run against the finished drive.

      *Add the Realtek WiFi driver as well* (recommended — your dongle is a
      `0BDA:8179` Realtek RTL8188EU, and there is a working driver for it in
      `05-wifi/`): add `--wifi` to the command. Same command, one extra flag:

      ```
      finish-efi.bat --wifi D:
      ```

      It installs `RtWlanU.kext` + `RtWlanU1827.kext` and raises `csr-active-config`
      to `0x0A77` — the union value that satisfies both the WiFi driver and the
      NVIDIA driver. See the WiFi section for the full procedure and the caveats.

      *If you'd rather do it by hand:* copy `04-usb\kexts\USBToolBox.kext` and
      `04-usb\kexts\UTBMap.kext` into `\EFI\OC\Kexts\`, copy
      `01-bootloader\SSDTs\SSDT-EC-USBX.aml` into `\EFI\OC\ACPI\`, add all three to
      `config.plist` (§3.5 shows the exact rows), then run
      `01-bootloader\OpenCore-1.0.8-RELEASE\Utilities\ocvalidate\ocvalidate.exe` on the
      generated `config.plist` and fix every error it reports.

- [ ] **6. Boot** from the stick and install macOS. If it stalls at
      *"[PCI configuration begin]"*, that is the missing `Above 4G Decoding` (§6) —
      re-run the 1401 app so it escalates `npci=0x2000` → `npci=0x3000`.
      **Before the first boot, read §3d** — the pitfalls list is the difference
      between a smooth build and an evening.

> **If you are doing the offline install (§2b), do this between steps 5 and 6
> instead** — the offline stick has to be laid out *before* you boot it:
> ```
> cd <the kit folder>\08-offline-installer
> make-offline-usb.bat 2      <- your USB stick's disk number
> download-macos-files.bat    <- ~15.7 GB, one time
> ```
> Then boot the stick, open **Utilities → Terminal** in the recovery environment, and
> run `/Volumes/UNPLUGGED/UnPlugged.command`. The installer then needs **no network
> at all**. See §2b for the whole procedure and the troubleshooting table.

**Already done, for the record:**
- [x] USB port map generated and validated → `04-usb\kexts\UTBMap.kext`
- [x] `SSDT-EC-USBX.aml` staged → `01-bootloader\SSDTs\`
- [x] Patched USB mapper built (remembers tested ports, checks for Administrator)
- [x] `finish-efi.py` built and tested — 45 automated checks, all passing
      (`06-tools\test_finish_efi.py`)
- [x] `preflight.ps1` built and tested — read-only fact collector with a blocker list
- [x] **Preflight run on the Ryzen PC — 0 blockers.** Confirmed facts:

  | Fact | Value | Consequence |
  |---|---|---|
  | CPU | Ryzen 5 1600, **6C/12T** | the 1401 app sets the core-count patch to `06` automatically |
  | Board / BIOS | PRIME A320M-K, SMBIOS `4801` (2019-04-25) | matches the kit's target |
  | GPU | **GTX 1650, 4 GB** | Path A confirmed; the other two cards stay out of the board |
  | Windows boot mode | **UEFI** | CSM-off is valid — no `mbr2gpt` needed |
  | Disk 0 | WD Green 240 GB **SATA SSD, GPT** | already GPT — the 1401 app will not be blocked |
  | BitLocker | **Off, fully decrypted** | not a blocker |
  | Storage controller | no RAID / VMD | AHCI is fine |
  | Ethernet | **Realtek RTL8111H** (`10EC:8168`) | covered by the included `RealtekRTL8111.kext` |
  | WiFi dongle | **Realtek RTL8188EU** (`0BDA:8179`) | not usable with macOS's own AirPort driver — the **vendor Realtek stack** in `05-wifi/` is what works, and it reconnects by itself (see the WiFi section) |
  | RAM | **8 GB** | workable, but 16 GB would be much more comfortable |
  | Python | 3.15.2, running as Administrator | `finish-efi.bat` will run |
  | Kit integrity | **23/23 files verified** on the Ryzen PC at the time (42 now, after the WiFi driver, the offline installer and the evidence logs were added) | the copy across was clean |

- [x] All 42 kit files verify against `SHA256SUMS.txt`

**Deliberately not done:**
- `config.plist` is **not** pre-built — the 1401 app generates it on the Ryzen PC, because
  it needs your real SMBIOS serials and core count, which cannot be guessed.
- The **NVIDIA driver is not installed** — that happens inside macOS after you boot.
- **Your board's BIOS has no `Above 4G Decoding` option** — **tested and confirmed**:
  you disabled CSM, saved, re-entered the BIOS, and it still did not appear. This is
  the expected, final behaviour of the A320 chipset (ASUS only exposed this option
  from B450 upwards). The 1401 app substitutes `npci=0x3000` and retries
  automatically if needed (§6). Nothing further to look for in the BIOS.

---

## 3c. After the macOS install — the step people forget

Installing macOS from the USB stick is only half of it. Right now the OpenCore EFI
lives **on the stick**, so the PC would only boot macOS with the stick plugged in.
This section moves it onto the internal drive.

**1. Install macOS.** Boot the stick → OpenCore → macOS installer → *Install macOS*.
Choose **Disk Utility → View → Show All Devices**, pick the **WD Green 240 GB**
(watch the size — it's the only disk), and use **"Erase All Content and Settings"**.
This wipes Windows, as planned, and creates a clean GPT partition map with a fresh
EFI partition.

> **Use "Erase All Content and Settings", not a targeted partition erase.**
> Your current EFI partition is only 200 MB (the Windows one). A whole-disk erase
> makes macOS lay down its own partition map with a properly sized EFI. A targeted
> erase would try to reuse the small Windows EFI and is where the
> *"not enough space in the EFI partition"* error comes from.

> **Skip the Setup Assistant if you are offline.** When the install finishes, switch
> back to the Terminal that UnPlugged left open and run:
> ```
> touch /var/db/.AppleSetupDone
> ```
> then reboot. macOS starts straight at the desktop instead of stopping on the
> "You're not connected to the internet" screen (§2b has the full picture).

**2. Copy the EFI onto the internal drive.** Still in macOS, or back in Windows:

   *In macOS* (easiest): open **Disk Utility → View → Show All Devices**, select the
   internal disk's EFI partition, mount it, then drag the **`EFI` folder** from the
   USB stick into it. The stick's EFI is at `/Volumes/<stick>/EFI`.

   *In Windows* (if you'd rather do it before rebooting into macOS): mount the
   internal drive's EFI partition with Windows' own `mountvol`, then copy the
   stick's **`EFI` folder** into it. **Replace** whatever is already there.

   ```
   mountvol E: /S          <- mount the hidden EFI partition as E:
   xcopy D:\EFI E:\EFI /E /I /Y    <- D: = your USB stick, E: = the EFI partition
   ```
   (`mountvol E: /S` is the standard way to reach an EFI partition from Windows;
   if E: is taken, pick another letter. The kit's `06-tools\MountEFI-master\`
   holds the **macOS** version of the same job — `MountEFI.py` /
   `MountEFI.command` — not a Windows one.)

**3. Reboot with the stick unplugged.** The PC should now boot straight into macOS.
If it doesn't, the OpenCore picker will show up — check that the internal drive's
`EFI\OC\config.plist` is the same one `finish-efi.bat` verified (it is; it's the
same folder you copied).

**4. Install the NVIDIA driver.** This is the whole point of Path A, and it happens
*inside* macOS after the first boot:

   - Run `05-gpu-nvidia\1401-Mac-2.7.2.dmg` (the macOS version of the same app), or
     the NullMoth `install.sh` from `05-gpu-nvidia\nullmoth-nvidia-2.7.2.tar.gz`.
   - The driver needs the OpenCore settings the app already set: `nvfb=1`,
     `nvaccel=1`, `csr-active-config` `0x0A43`, `SecureBootModel Disabled`, and
     `Lilu.kext` + `AMFIPass.kext` loaded. `finish-efi.bat` checks all of these.
   - **Reboot after installing.** The card comes back as a full Metal display device.
   - **Then apply the `nullmoth-remove` rule (§3d.2)** — put `nullmoth-remove` into
     `NVRAM → Delete` in the internal drive's config. Without it the card silently
     drops back to the 5 MB firmware framebuffer the next time the 1401 app's
     removal tools have been used.

**5. Sanity checks.** In macOS: *System Information → Hardware* should show the
**GTX 1650** with 4 GB VRAM. *System Information → Graphics/Displays* should show
Metal. Sound should work (AppleALC + `alcid=13`). Ethernet should show a link.
**WiFi works too — but only with the vendor stack installed the way the WiFi
section below describes.** The dongle in `05-wifi/` is the right one; the macOS
Wi-Fi *menu* stays greyed (that is expected), but the network connects by itself.

**6. Optional — more USB ports.** If the front-panel header cable gets fixed, re-run
`04-usb\tool-windows\Windows-patched\Windows.exe` with a device plugged into each
front port, regenerate `UTBMap.kext`, and re-run `finish-efi.bat`. The current
6-port map works; this is only for convenience.

**7. The 1 TB external drive becomes your storage drive.** Once macOS is installed
and working, the drive's `UNPLUGGED` partition is a **~929 GB ExFAT volume** that
macOS can read and write. It already holds the macOS payload (14.6 GB) and the kit
(~2 GB), so there is roughly **910 GB free** — and it is immediately usable as a
shared drive between Windows and macOS, with no reformatting at all.

If you would rather have a native macOS volume, open **Disk Utility** in macOS and
**Erase** the `UNPLUGGED` partition to **APFS** with a suitable name. Two things to
know before you do:

- **Do it only after the install works.** Erasing it earlier destroys the macOS
  payload, and the offline installer is gone (you would have to download the
  14.6 GB again).
- **Erasing it deletes the payload and the kit copy** — after that the drive is
  purely a data drive, and a future reinstall would need the payload fetched again.

**Keep the small `EFI` partition too.** The `EFI` partition (2 GB, FAT32) holds the
OpenCore bootloader for the internal SSD once you copy it there (§3c step 2), and
keeping the drive's own EFI means you always have a working OpenCore to boot from.

---

## 3d. The pitfalls that cost us the most time — read this before you boot

Everything below was paid for in real debugging sessions on **this** machine.
None of it is theory. Each entry says **what you will see**, **why it happens**
and **the exact fix**.

> **If you remember only five things:**
> 1. `nullmoth-remove` must sit in `NVRAM → Delete`, or the GPU silently drops to
>    the 5 MB firmware framebuffer (3d.2).
> 2. The 1401 app rewrites *every* OpenCore it finds — the fallback stick must
>    stay GPU-free (3d.1).
> 3. The Wi-Fi needs the **vendor stack in the vendor's own layout**, installed by
>    `mcode-install-wlan.sh` — the kext alone cannot connect (3d.5).
> 4. Let the **app** write the saved-network file; a hand-written one is silently
>    ignored (3d.6).
> 5. Unmount and fsck the ESP after you mount it, or OpenCore stops logging (3d.9).

### 3d.1 The 1401 app rewrites *every* OpenCore it finds

**What you will see:** a config you did not touch changes behind your back — the
fallback stick stops being a GPU-free fallback, or your edits to the internal
drive's `boot-args` are undone.

**Why:** the 1401 app (including the macOS `1401-Mac-2.7.2.dmg`) edits `boot-args`
in every OpenCore installation it can reach, every time it runs.

**The fix:** the **fallback stick stays GPU-free**. Its boot-args are the dormant
string and nothing else:

```
-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff
```

No `nvfb=1`, no `nvaccel=1`, no `nvrmsettle`, no `csr` change. If it is ever
re-armed, put it back with `06-tools\restore-stick-safe.ps1` (Lenovo) or
`/Volumes/MACOS-SETUP/safe-baseline/restore-stick-safe.sh` (Mac).

**Never do GPU experiments on the stick.** A GPU-armed boot freezes at
`EXITBS:START` and reboots in a loop, which strands the machine. All GPU work
belongs on the internal SSD.

### 3d.2 The 5 MB display — the stale `nullmoth-remove` flag

**What you will see:** the driver is installed, all four NullMoth kexts are
loaded, the card is claimed — and `system_profiler` still says **VRAM 5 MB**, no
Metal, and the display runs at 1280×1024.

**Why:** the picker's *"1401: Remove NVIDIA driver"* / *"Start once without NVIDIA
driver"* tools set an NVRAM flag,
`7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove`. The driver's own
`nvrm_driver_off()` returns true while that flag exists, so the card is published
as the *firmware* framebuffer only. **The flag is not cleared when the driver is
reinstalled.** This is the single most confusing failure in the project.

**The fix (permanent):** in the **internal SSD's** config, add `nullmoth-remove`
to `NVRAM → Delete → 7C436110-…`, so OpenCore removes it at every boot:

```
NVRAM → Delete → 7C436110-AB2A-4BBB-A880-FE41995C9F82
    boot-args
    ForceDisplayRotationInEFI
    csr-active-config
    nullmoth-remove          ← this one
```

Check it after every boot:

```bash
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove   # must NOT exist
nvram nullmoth-nv-ok                                          # 1 = the card is happy
```

Keep `nullmoth-remove` **out of the stick's** config, so the stick's removal
tools keep working.

### 3d.3 The driver on + the card hidden = a boot that never finishes

**What you will see:** verbose output stops at `EXITBS:START` and the machine
reboots itself, over and over.

**Why:** with `nv_disable=1` the card never appears to the driver, and the
driver's "wait for the GPU" hold is only released when the card appears.

**The fix:** never arm the GPU on the fallback — the stick's `-nvoff` exists for
exactly this reason. The internal drive runs the driver **on**, with the card
visible (`nullmoth-remove` deleted, see 3d.2).

### 3d.4 The picker can come up empty, or hide what you need

Two different settings, two different symptoms:

| Setting | Value | Why |
|---|---|---|
| `Misc → Security → ScanPolicy` | **`0`** | **`3` (or `0x3`) scans nothing.** With the lock bits set and no allow-list OpenCore scans no volumes, and a custom entry still needs its partition handle — so *both* the auto-scanned macOS entry and a custom entry vanish and the picker shows only the tools |
| `Misc → Boot → HideAuxiliary` | `true` on the internal drive | hides the auxiliary entries — the macOS **recovery** entries and `Reset NVRAM`. Press **Spacebar** at the picker for Extended Mode: everything is still there, nothing is removed |
| `Misc → Boot → Entries` | add `macOS 15 (internal SSD)` | a deterministic fallback: the same target as the auto-scanned `Macintosh HD`, reached through a static device path. If the auto-scan ever fails, this is what still boots |

### 3d.5 The Wi-Fi needs the vendor stack in the vendor's own layout

**What you will see:** the app asks for the password on every boot, "forgets" the
network, or never scans at all — even though the kext is loaded and the dongle
is present.

**Why:** the Realtek *"Wireless USB OC Big Sur Adapter"* is not a driver plus an
app. It is a driver plus a GUI app plus a **setuid-root helper** plus a **store
of saved networks**, and those only work when they sit in the directory the app
expects.

**The fix:** install it with the script in this kit, which puts every piece where
the app looks for it:

```bash
bash 06-tools/mcode-install-wlan.sh      # on the Mac
```

It creates exactly this layout:

```
/Library/Application Support/WLAN/StatusBarApp.app     the GUI (scan / join / Profiles)
/Library/Application Support/WLAN/RtWlanHelper          root, mode 4755 (setuid)
/Library/Application Support/WLAN/com.realtek.utility.wifi/ProfilesList.plist   the saved network
/Library/LaunchDaemons/Wlan.SoftwareDaemon.plist        runs the helper as ROOT, at boot
/Library/LaunchAgents/WlanAC.plist                     runs the app at login
```

The **root LaunchDaemon** is the part that matters: it starts during boot, reads
the archived profile and associates the dongle **before anybody logs in**. That is
what makes the network come up by itself. The app is only the UI.

To undo it later: `bash 06-tools/mcode-revert-wifi.sh`.

### 3d.6 The saved-network file must be written by the app itself

**What you will see:** you join the network, it works — and after the next reboot
the app asks for the password again. Its log says
`ERROR!! LastNetStack(<SSID>)/Profile() mismatch`.

**Why:** the store is an **`NSKeyedArchiver`** plist, not a plain dictionary. A
hand-written `{"<SSID>": {…}}` passes `plutil -lint`, is written to disk, and is
then **silently ignored**.

**The fix:** let the app write it. Join once in the app's own dialog; the file
then contains the archived table and `setDefaultProfileState:: <SSID> , State:1`,
which is what makes it re-join by itself at the next login. Do not hand-edit it.

### 3d.7 Three install traps (all hit in one session)

1. `cp -R` of the app bundle **breaks its code signature**
   (`a sealed resource is missing or invalid`, `bAppSigned=0`). Re-sign it:
   `sudo codesign --force --deep --sign - "<app>"`.
2. A `LaunchAgent` whose `StandardOutPath` points into `/var/log` fails with
   `last exit code = 78: EX_CONFIG` — launchd cannot create that file as the
   user. Put the logs in `~/Library/Logs/`.
3. The `com.realtek.utility.wifi` directory must exist and be writable by the
   user, or the app aborts on startup.

### 3d.8 Do not mix drivers, and do not re-enable our old daemon

* **Never install the native `RTL8188EAirport.kext` next to the vendor kext.**
  Two IO80211 providers on one adapter = device-access conflicts. It is kept in
  `05-wifi/kexts/` for reference only — and it never attaches at boot anyway.
* **Our old `com.mcode.wifi` daemon is parked**
  (`com.mcode.wifi.plist.disabled-*`). It ran `wpa_supplicant` with a saved
  profile, but the Realtek `osx` shim never receives scan results back from the
  driver, so it can never associate. Leave it parked.
* **The macOS Wi-Fi menu stays greyed** — that is expected, not a fault. Apple's
  stack does not own this adapter (`networksetup -setairportnetwork` answers
  *"All Wi-Fi network services are disabled"*); the vendor menu-bar app is the UI.

### 3d.9 Unmount and fsck the ESP after you mount it

**What you will see:** after a macOS session that mounted the ESP, the next boot
produces **no OpenCore log** — and the log is the only record of what the
bootloader actually loaded.

**Why:** OpenCore writes its log to the ESP root only when the FAT is clean.
macOS writing to the ESP leaves it dirty.

**The fix** — after **any** mount:

```bash
sudo diskutil unmount /dev/disk0s1
sudo fsck_msdos -y /dev/disk0s1
```

Use `diskutil unmount`, not a bare `umount`: a bare `umount` can fail with
*"Resource busy"*, and an `fsck_msdos` that then runs against a mounted volume
does nothing ("NO WRITE") and leaves the FAT dirty.

### 3d.10 The stick's `SSDT-HPET.aml` is ASL source, not compiled AML

OpenCore rejects it with *"Invalid Parameter"*. Keep that entry **disabled**.
A real compiled AML is still missing for the Darwin 21 recovery — and the
macOS 15.8.3 recovery entry is hidden behind **Spacebar** in the picker.

### 3d.11 `Kernel → Block` for IONDRVSupport cannot work on macOS 15.8.3

The 1401 app sets it; OpenCore logs *"Prelinked blocker (Exclude) … - Unsupported"*
because that kext lives in the sealed `SystemKernelExtensions.kc`, not in the
BootKC. **It does not matter:** with the driver on, the driver's own
`NVRMFBClaim` holds the IOFramebuffer match category and blocks
`IONDRVFramebuffer` itself.

### 3d.12 Use exactly the 25 patches

`03-amd-patches/patches-master.plist` is the verified set — **25 patches**.
Enabling two PAT-patch variants (a `15.0+` **and** a `10.13+` one) breaks
HDMI/DP audio and can stop the boot (§3 step 6). Do not add patches of your own
"just in case": two extra AMD patches were tried while chasing a crash, and they
changed nothing at all.

### 3d.13 "About This Mac" opens nothing — a known limitation

**What you will see:** the Apple-menu *"About This Mac"* item launches *System
Information*, which intermittently crashes with `EXC_BAD_ACCESS`/SIGBUS **inside
the kernel** (`io_registry_entry_from_path`, reached from the "is the memory
upgradeable" query).

**Why:** it works on the GPU-free stick and crashes with the driver active, so
the trigger is the NullMoth driver registering its PCI service.

**It is cosmetic and not fixable from the config.** The GPU is at 4 GB / Metal 3,
the Wi-Fi reconnects by itself, and `system_profiler` is healthy.

**Workaround:** *System Settings → General → About*, or `system_profiler` in the
Terminal.

### 3d.14 Never let a credential reach a public repository

The offline installer writes the network name and password to
`wifi-credentials.txt` **next to the script**. That file is git-ignored and must
stay that way. This repository is public: a password that reaches git history
stays reachable even after a history rewrite — rotate it at the router if it ever
leaks.

---

## 4. Which macOS? — **15.8 Sequoia, decided**

**Install macOS 15.8 Sequoia.** That is the version this whole kit is built, staged
and verified against, and it is the right call for your hardware.

| | macOS **15.8 Sequoia** ✅ | macOS 26 Tahoe |
|---|---|---|
| NVIDIA driver (NullMoth) | *"15.5 Sequoia or later (tested 15.7.x and 15.8.1)"* | supported, but less exercised |
| **GTX 1650 sleep/wake** | fine | **open bugs** — noted in the 1401 app's own guidance |
| Recovery image in the bundle | ✅ the Sequoia one, Apple-verified | a different one — would have to be fetched |
| Offline payload | ✅ **downloaded and verified** (14.6 GB) | another ~16 GB to fetch and verify |
| CPU | Zen 1 (Ryzen 5 1600) — the most-tested AMD combo | works, but newer kernel + older CPU = more edges |
| Long-term | solid | the *last* Hackintosh release ever (macOS 27 is Apple-silicon only) |

**The deciding factor is the GPU.** Your GTX 1650 has open sleep/wake bugs on Tahoe,
and sleep is the single most common thing that goes wrong on a Hackintosh. Sequoia is
the branch the driver has the longest track record on, and it matches a confirmed
Ryzen 5 1600 / AM4 build.

**What switching to 26 would actually cost:** a new Tahoe recovery image
(~844 MB), a new Tahoe payload (~16 GB) to download and verify, a re-paired
recovery/payload set for the offline installer, and a re-run of every verification
step — plus a less-tested combination of a Zen 1 CPU, a Turing GPU and the newest
macOS. Possible, but it buys "newest" at the price of "most likely to work".

**If you still want Tahoe 26**, say so before the app runs and I will fetch the
Tahoe recovery and payload and rebuild the bundle around them. It is a couple of
hours of downloads, not a different plan.

---

## 5. Kexts you must NOT load

In `02-kexts/optional-not-needed/`:

- `SMCProcessor.kext`, `SMCSuperIO.kext`, `SMCDellSensors.kext`, `SMCLightSensor.kext`,
  `SMCBatteryManager.kext` — Intel/laptop only. On Ryzen they do nothing or cause panics.
- `AppleALCU.kext` — USB-audio variant; you have ALC887, use `AppleALC.kext`.
- `USBInjectAll.kext` — **not shipped here on purpose.** It does not work on AMD and it
  corrupts Apple's port map. This is likely part of why your last attempt died.

---

## 6. Your GPU: GTX 1650 (Path A) — confirmed

You've chosen the **GTX 1650**, so this kit is on **Path A**. The good news: the 1401 app
does most of the hard config work for you.

**What the 1401 app does for you** (verified by reading its source):

| Task | Handled by 1401? |
|---|---|
| Fetches the **AMD Vanilla kernel patches** from `laobamac/AMD_Vanilla` | ✅ automatic |
| Sets the **core count** to your real core count (it reads your CPU) | ✅ automatic — it rewrites the `cpuid_cores_per_package` patch's `Replace` byte for you |
| Picks the right **PAT patch** (it disables Algrey's, enables Shanee's for AMD) | ✅ automatic |
| Sets `csr-active-config`, `boot-args`, `Kernel → Block`, `SecureBootModel` | ✅ automatic |
| Builds the whole USB stick including the macOS installer | ✅ automatic |
| **Your SMBIOS serials** | ✅ generates them |
| Your **USB port map** | ❗ **you already did this** — `04-usb/kexts/UTBMap.kext` |
| `SSDT-EC-USBX` | ⚠️ the app generates **board-specific** `SSDT-EC.aml` + `SSDT-USBX.aml` instead — use those, not the generic one (§3.3) |

**What it will set for you:**
- `csr-active-config` = `0x0A43`
- `boot-args` = `nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0`
- `Kernel → Block` = `com.apple.iokit.IONDRVSupport` (Strategy `Exclude`)
- `SecureBootModel` = `Disabled`

**The boot-args the finished machine actually runs** — check yours against this
list before the first boot:

```
-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4
-nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0
nvrmsettle=10000
```

* `-v` and `keepsyms=1` — **keep them**. Verbose boot is the only diagnostic
  channel you have when the screen is the problem, and `keepsyms` keeps the
  kernel symbols so a panic can be read.
* `alcid=1` — the audio layout ID belongs in `boot-args` (§3 step 12).
* `npci=0x2000` — the PCI-space setting; the app escalates it to `npci=0x3000`
  itself if this board needs it (§6).
* `nvrmsettle=10000` — **keep it**: it gives the card time to settle before the
  framebuffer is published, and it is part of what upstream's 1401 asks for.

**Your GTX 1650 is supported.** It's a Turing card (`10DE:1F82`), and the NullMoth driver
ships a 247-entry table of NVIDIA display-card IDs covering GTX/RTX/Quadro families across
macOS 15. The app's own self-test asserts every one of those IDs is accepted.
### 3d.15 The machine can stop answering on the network

**What you will see:** the machine is powered on, but SSH times out and the
address it had yesterday answers nothing — a sweep of the whole subnet finds no
other host on it.

**Why:** two candidates, and from another machine you cannot tell them apart:

1. **It went to sleep.** Turing sleep/wake bugs are a known open item (§4, §6),
   and a sleeping Mac drops its Wi-Fi association and disappears from the
   network entirely.
2. **The link was lost while it was awake.** The root helper associates the
   dongle **at boot** — that is the path that is proven to work unattended
   (§3d.5). A link that drops *later* may not come back by itself until the next
   boot.

**The fix:** go to the machine. If it is asleep, wake it (a key press or the
power button) and look at `ifconfig en1` — if the helper re-associated, `en1`
has its address again and SSH comes straight back. If it is awake and `en1` has
no address, open the vendor app and re-join the network once; its own log says
whether it associated (`WirelessAssoc`, `ApplyTheProfileAndTryToConnect`).
Rebooting always works, because the boot-time association is the one that
never fails.

### 🪄 Your three NVIDIA cards, compared

You own three NVIDIA cards. **The GTX 1650 is by far the best one for this project** — it
is the only one that can run macOS 15.8 with Metal acceleration. The other two were
evaluated and rejected.

| | **GTX 1650** ✅ | **GTX 1030 2GB** | **GTX 210 1GB** |
|---|---|---|---|
| Architecture | **Turing** (TU117) | Pascal (GP108) | Tesla 2.0 (**GT218**), 40 nm |
| Year | 2019 | 2017 | 2009 |
| Bus interface | PCIe **3.0** x16 | PCIe 3.0 x16 | PCIe **2.0** x16 |
| **Metal acceleration** | ✅ **yes** (NullMoth is a Metal driver) | ⚠️ **no** — the legacy Web Driver path runs **OpenGL-only** on 10.14+ | ❌ **none at all** — Metal begins at Kepler |
| Route to macOS 15.8 | **1401 app + NullMoth** | OCLP root patches + NVIDIA Web Driver | **no viable route** |
| Hardware encode (NVENC) | ✅ yes | ❌ no (GP108 has no encoder) | ❌ no |
| Decode | H.264 / HEVC / VP9 | H.264 / HEVC / VP9 | H.264 + MPEG-2 only |
| Relative speed | fastest of the three | ~⅓ of the 1650 | slowest |

**Why the GTX 1650 wins by such a margin:** NullMoth is built on NVIDIA's r615 GSP
firmware stack, and **GSP only exists on Turing and newer**. NullMoth's own
`docs/CARD-SUPPORT.md` says so directly: *"Pascal, Maxwell, Kepler, and earlier cards
need a different kernel/firmware implementation. They are outside the present GSP-based
driver."* Your GTX 1650 is listed in the supported table (status: *Pending* — the driver
is developed against an RTX 5060, so Turing support is real but less battle-tested).
Everything in this kit — the 1401 app, the boot-args, `csr-active-config`, the AMFI
bypass — is built around that driver.

**Why the GTX 1030 is not a substitute:** it is Pascal, so it is *outside* NullMoth. Its
only route to modern macOS is OCLP's patched legacy NVIDIA Web Driver, which on 10.14 and
newer runs **OpenGL-only with no Metal acceleration**, needs **root volume patches that
are wiped by every macOS update** (you re-patch after each update), and forces lowered
SIP. That is the "hard way" NVIDIA Hackintosh — the exact complexity this kit exists to
avoid — and it would also mean rebuilding `config.plist` by hand instead of using the
1401 app. Its 2 GB / 64-bit memory and missing NVENC encoder make it the weakest of the
two modern cards as well.

**Why the GTX 210 is a dead end:** the GT218 predates Metal entirely, and Apple never
shipped a GT218 — the community compatibility matrix lists the GeForce 210 as
*unsupported in every macOS release*. Its theoretical ceiling is the 10.9–10.11 era with
hand-written NVCAP injection (a Chameleon-era technique, pre-WhateverGreen): a 2011
interface on a 2026 board, with no Metal, no HEVC, and no current app support.

**Practical instruction: the GTX 1650 stays in the A320M-K's PCIe slot.** Put the GTX 1030
and the GTX 210 aside — they can drive Windows in another machine, but swapping either
one into the x16 slot would leave you with no usable display output from macOS.

### The `Above 4G Decoding` situation on your A320M-K

**Settled: the option does not exist on this board, and that is final.** You disabled
CSM, saved, re-entered the BIOS, and `Advanced → PCI Subsystem Settings` still shows only
`SR-IOV Support`. The A320 chipset is below the B450 where ASUS began exposing Above 4G
Decoding, so there is no BIOS path to it. **The workaround is boot-arguments, and the
1401 app is built to handle exactly that:**

- The app **reads your BIOS setting directly from firmware** (via the Windows `Setup`
  registry variable) and tells you its current state in the guide screen.
- If `Above 4G Decoding` is missing or off, it adds **`npci=0x3000`** to `boot-args` —
  the Dortania-documented equivalent. (For reference: `npci=0x2000` first, then
  `npci=0x3000` on the next failure, if a discrete GPU is present.)
- The app has a **self-repair loop**: if a boot log shows the screen stopped at
  *"[PCI configuration begin]"*, it rewrites `boot-args` and rebuilds — escalating
  `npci=0x2000` → `npci=0x3000` automatically on successive attempts.

So the flow is: **run the app, boot, and if it stalls at PCI configuration, let the app
repair it.** You are not stuck without a workaround.

**One caveat from the app's own guidance:** with the NVIDIA driver active, the card's
large memory window must sit above 4 GB. On boards where the BIOS option is genuinely
absent, `npci=0x3000` is the documented substitute, but it is not a perfect replacement
in every case — the app's guide screen will warn you if the BAR can't be mapped.

> **Watch for this in the app's guide screen.** The 1401 guide branches on the
> boot-arguments: when `nvfb=1` is present (i.e. an NVIDIA build, which is yours) it
> takes the strict branch and treats Above 4G as **required** — and if the app decides
> it is missing it will say *"check the board manual; if unavailable, stop and report
> it."* When `npci=` is already in `boot-args` it takes the benign branch instead
> ("On if you have it", not required). **If the guide tells you to stop and report a
> missing Above 4G option, that is a wording artifact of the app, not a real blocker** —
> your board cannot offer the option at all, and `npci=0x3000` is the documented
> substitute. Report it and continue; do not abandon Path A over that message.

### The three things that can still kill Path A

1. **`Above 4G Decoding` missing → mitigated, not fatal.** Confirmed missing on your
   board; the app adds `npci=0x3000` and retries automatically. Only if the boot *still*
   stops at PCI configuration with `npci=0x3000` does the app tell you to send logs.
   That is the real failure point — and on the A320 it is unlikely, since the A320's
   x16 slot is PCIe 3.0 and a GTX 1650 fits comfortably. Two reasons the GTX 1650 is
   a relatively forgiving card here: it sits in the **CPU-attached PCIe 3.0 x16 slot**
   (not a chipset Gen2 lane), and a 128-bit / 4 GB card has a modest large-memory
   aperture, so it needs far less room above the 4 GB boundary than a 24 GB card would.
   **Watch for it anyway:** it is the one symptom that means "this GPU path isn't
   working on this board", and the fallback would be Path B (a Radeon).
2. **AMFI and code signing are disabled system-wide.** `amfi=0x80` +
   `amfi_get_out_of_my_way=0x1` turn off macOS's kernel code-signing enforcement. That is
   what lets the unsigned NullMoth driver load. Don't put anything sensitive on this
   machine, and expect Gatekeeper to behave oddly.
3. **Turing is still upstream's "validation pending".** Expect rough edges: sleep/wake bugs,
   and possibly no hardware video encoding.

### Practical notes for running the 1401 app

- Run it **as Administrator**.
- It needs **internet access** — it downloads the AMD kernel patches, the SMBIOS data and
  the driver at build time.
- Keep the **entire `1401` folder together** (its own README says so).
- **The app writes the whole USB stick**, including `config.plist`. If it offers to build
  the EFI for you, let it — then open the resulting `config.plist` and check:
  - `Kernel → Add` contains `USBToolBox.kext` **before** `UTBMap.kext`
  - `UTBMap.kext` has an **empty `ExecutablePath`** (it's a plist-only kext)
  - `ACPI → Add` contains an EC table and a USBX table — but **not both pairs** (§3.3)
  - `Kernel → Quirks → XhciPortLimit` = **false**
- After the app finishes, **run `06-tools\finish-efi.bat <your stick letter>`** — it
  copies your USB map and the SSDT onto the stick, adds them to the generated
  `config.plist`, enforces the boot-args / quirks / `SecureBootModel` /
  `csr-active-config` that the NVIDIA driver needs, and then runs
  `ocvalidate.exe` and prints a PASS / FAIL / WARN report (§3b step 4).
  Do this **instead of** hand-editing the plist — it is the same work, without the
  chances to typo a path.
- If you would rather check by hand, open the generated `config.plist` and confirm:
  - `Kernel → Add` contains `USBToolBox.kext` **before** `UTBMap.kext`
  - `UTBMap.kext` has an **empty `ExecutablePath`** (it's a plist-only kext)
  - `ACPI → Add` contains an EC table and a USBX table — but **not both pairs** (§3.3)
  - `Kernel → Quirks → XhciPortLimit` = **false**
  - `Kernel → Emulate → DummyPowerManagement` = **true** (it is under *Emulate*, not *Quirks*)
- After the app finishes, **run `ocvalidate.exe`** on the generated `config.plist` before
  booting.

**Path B — a Radeon (if you change your mind later)**
RX 580 8GB or RX 6600 in the x16 slot. Natively driven, no 1401, no AMFI hacks, DRM intact.
You keep everything else in this kit; you just don't install `05-gpu-nvidia`, and you
hand-build `config.plist` yourself per §3.

---

### 📶 WiFi: making your Realtek RTL8188EU work — no new hardware

The preflight read your dongle's hardware ID: **`0BDA:8179` = Realtek RTL8188EU/EUS**.

macOS's built-in AirPort driver only speaks Broadcom and Atheros, so this dongle
**cannot work natively**. But there is a working driver for this exact chip, and it
is already in this kit.

**What is in the kit:** `05-wifi/` holds the Realtek *"Wireless USB OC Big Sur
Adapter"* driver (V17), with the two kernel extensions extracted from it:

| Kext | What it is |
|---|---|
| `RtWlanU.kext` (v1830.32.b27) | **the one that binds your dongle** — its IOKit personality is literally named `RTL8188EU_8179` |
| `RtWlanU1827.kext` (v1827.4.b36) | covers the RTL8188CU / RTL8192CU family; harmless to load alongside |

#### The one real conflict — and how it dissolves

Two drivers can want different `csr-active-config` bits: the NVIDIA driver needs the
specific `0x0A43` value, and the **native** Airport kext wanted *"SIP Security must
be disable (Fully disable)"* (`0x0077`). Those look like they collide. They don't —
you take the **union**:

```
0x0A43   bits the NVIDIA driver needs
0x0077   csrutil disable -- SIP fully off, what the *native* kext wanted
------
0x0A77   the union -- contains every bit of BOTH
```

`0x0A77 & 0x0A43 == 0x0A43`  ✅ NVIDIA driver satisfied
`0x0A77 & 0x0077 == 0x0077`  ✅ native kext satisfied

**Which value do you actually need?**

| Where | Value | Why |
|---|---|---|
| **The internal SSD (your machine)** | **`0x0A43`** | this is what the finished machine runs — GPU **and** the vendor Wi-Fi, both working. The **vendor** Realtek stack does *not* need SIP fully off |
| **The GPU-free fallback stick** | `0x0A77` | no GPU lives there; the union keeps the Wi-Fi side happy and costs nothing |

`finish-efi.bat --wifi` writes `0x0A77`. That is the right value for the
**fallback stick**, and harmless on the internal drive (it is a strict superset
of `0x0A43`) — but the machine itself only needs `0x0A43`.

> **Never add the native `RTL8188EAirport.kext`** from `05-wifi/kexts/` next to the
> vendor kext. It is kept there for reference only: it wants the `0x0077` bits, and
> two IO80211 providers on one adapter means device-access conflicts. See §3d.

#### Apply it — one command, on the stick, before you install

```
cd <the kit folder>\06-tools
finish-efi.bat --wifi D:        <- replace D: with your USB stick's letter
```

It copies `RtWlanU.kext` + `RtWlanU1827.kext` into `\EFI\OC\Kexts\`, adds both to
`Kernel → Add` in the array format OpenCore 1.0.8 uses (`Arch` = `Any`), and sets
`csr-active-config` to `0x0A77`. Doing this **before** the install means the
correct EFI gets copied to the internal drive in §3c and the WiFi config travels
with it.

#### Then, inside macOS

> **Do this first:** install the vendor stack with the kit's script, which puts
> every piece where the app expects it:
> ```bash
> bash 06-tools/mcode-install-wlan.sh      # on the Mac
> ```
> The app's own installer does **not** lay out the setuid helper and the saved
> network correctly on its own — that is exactly how the "it forgets the password
> on every boot" problem starts. §3d.5 has the whole story.

1. Unzip `05-wifi\Wireless.USB.OC.Big.Sur.Adapter-V17.zip` and open
   **"Wireless USB OC Big Sur Adapter.app"**. It installs the menu-bar helper
   (`RtWlanHelper`) the driver uses to connect, and re-copies the kexts into your
   EFI. It also re-runs its own `PlistBuddy` merge over `Kernel → Add` — usually a
   no-op, since the entries are already there with identical content.
   **Join your network once in the app's own dialog** — the app has to write the
   saved-network file itself (§3d.6); a hand-written file is silently ignored.
2. **Plug the dongle into a rear port.** Your USB map only covers the six rear
   ports; the front-panel header is not mapped, so a dongle in the front won't be
   seen.
3. Reboot. The WiFi menu should appear in the menu bar.

#### If you need WiFi *during* the installation

The installer needs ~10 GB of network, so the dongle has to work in the recovery
environment too. `finish-efi.bat --wifi` stages the kext and the utility for this.
If the adapter shows up but will not connect, launch Realtek's utility from the
installer's Terminal:

```
/Volumes/<your stick>/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp
```

(`<your stick>` is the volume name macOS gave the USB stick — visible in the
installer's Disk Utility or the Terminal's `ls /Volumes`.) Note that `open` and
`nohup` do **not** exist in the recovery environment, so run the binary directly
rather than through them. Once the network is connected, the connection keeps
working even if you close the Terminal.

If that does not get you online, use one of the fallbacks in §2 — a phone hotspot,
phone-over-USB tethering, or an offline installer built with `gibMacOS` on Windows.

#### If it doesn't come up

Re-apply the config on the internal EFI. `finish-efi.py` is plain Python 3 and runs
on macOS too:

```
python3 "<the kit folder>/06-tools/finish-efi.py" --wifi /Volumes/ESP/EFI/OC/config.plist
```

You need Python 3 on macOS for this — and you need it anyway for the kit's
`ProperTree` / `MountEFI` / `GenSMBIOS` tools. Install it free with:

```
xcode-select --install
```

#### Honest notes

- **The driver is a closed-source binary** with no published source, released by an
  individual on GitHub. It is the community's working solution for this chip, but
  you are trusting a stranger's binary. The SHA256 published upstream
  (`f71ab9e6e85767e2a711a919ff10bceb28de612d9df40e7a3d5befc72967bbba`) matches
  what is in `05-wifi/`, and it is in `SHA256SUMS.txt` so the copy across is checked.
- **Full SIP off is a real security trade-off.** Fine for a personal machine doing
  nothing sensitive; a genuine decision, not an oversight.
- **This chip is 2.4 GHz-only and USB 2.0** — it will be the slowest link in the
  system. Your Ethernet is faster and works today.
- **You can undo it.** `finish-efi.bat` writes `config.plist.bak` next to the
  config. To go back, restore that file, or just set `csr-active-config` back to
  `0x0A43` and remove the two `RtWlanU*` entries.
- **Do this after the base system boots cleanly.** If the NVIDIA driver ever
  misbehaves, restore the backup and you are back to a clean build.

---

## 7. Verification I performed
- All 42 files in `SHA256SUMS.txt` pass their SHA256 checks — no corrupt downloads
- `BaseSystem.dmg` was verified chunk-by-chunk against Apple's `BaseSystem.chunklist` at download
  time ("Image verification complete") — it is an authentic, unmodified Apple image
- `1401-Windows-2.7.2.zip` SHA256 matches the **official** `SHA256SUMS.txt` published upstream ✅
- `1401-Windows-2.7.2.zip` confirmed to embed `nullmoth-nvidia-2.7.2.tar.gz` (264 MB) — you don't need both
- Every required kext confirmed to contain its `Contents/MacOS` binary
  (`AppleMCEReporterDisabler` and `UTBDefault` are intentionally codeless plist-only kexts)
- AMD `patches-master.plist` confirmed to include `15.0+` patch variants (Sequoia/Tahoe)
- `ocvalidate.exe` and `macrecovery.bat` confirmed present for Windows use

**Not verified:** that these boot on your specific board. The `Above 4G Decoding` question
is now **closed** — you tested it (CSM off, option still absent), it is a genuine A320
chipset limitation, and the 1401 app covers it with `npci=0x3000` (§6). Everything else
that can only be settled by trying it is still open: the actual boot, the 1401 app's
generated `config.plist`, `ocvalidate.exe`, and the NVIDIA driver loading.

---

## 8. Licensing / ethics

- macOS is licensed for Apple hardware only. This is a well-known, unenforced constraint, but it
  is the actual legal position.
- The NullMoth driver is **PolyForm Noncommercial 1.0.0** — personal, research, and non-profit use
  only. You may not sell machines with it installed.
- OpenCore, Lilu, VirtualSMC, WhateverGreen, AppleALC and the rest are open source and free to use.
- **The Realtek WiFi driver in `05-wifi/` is the exception**: it is a **closed-source
  binary** with no published source, released by an individual maintainer on GitHub.
  Its SHA256 is published upstream and matches what is in the kit, and it is listed
  in `SHA256SUMS.txt` — so you can verify exactly what you are running — but you are
  trusting a third party's binary rather than reading the code. It is the community's
  working solution for the RTL8188EU, and it is optional: everything in this kit
  works without it, over Ethernet.
