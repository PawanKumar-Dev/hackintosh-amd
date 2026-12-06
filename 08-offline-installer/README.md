# Offline macOS installer (no network needed during the install)

Everything here is for **Path A (GTX 1650 + NullMoth)** on the ASUS PRIME A320M-K.

## Why you need this

The macOS Sequoia *recovery* installer in `07-macos-installer` is only **844 MB**.
It downloads the rest of macOS — about **10 GB** — from Apple while it installs.
There is no offline mode in that installer.

You are on **WiFi**, and the Realtek dongle's driver needs to be running inside the
installer before it can reach Apple's CDN. That is a fragile dependency.

The way around it: **download macOS once on Windows (where your WiFi works
perfectly), carry the files on the stick, and let the installer use the local copy
instead of the network.**

The tool that does this is [**UnPlugged**](https://github.com/corpnewt/UnPlugged) by
corpnewt — the author of gibMacOS and OpenCore Legacy Patcher. It has been tested
from 10.7 up to **Sequoia**.

## What you need

| | |
|---|---|
| USB drive | **32 GB or larger.** The payload alone is 15.7 GB. A 1 TB external HDD is ideal. |
| Time | The download is ~15.7 GB. On a decent line, 30–90 minutes. |
| Free space | ~16 GB on the UNPLUGGED volume. |

A 16 GB stick is **not** enough for this method.

> **If you are using a 1 TB external HDD (or any drive over 256 GiB):** the 1401 app
> will refuse it at first with *"is larger than any USB stick 1401 expects - confirm it
> is not a backup drive"*. Confirm it, after backing up whatever is on the drive. The
> app writes its own 16 GiB FAT32 partition and leaves the rest of the disk free —
> which is where the offline payload goes. Plug it into a **blue USB 3.1 port**, not a
> black USB 2.0 one: 15.7 GB over USB 2.0 takes hours.

## The three steps

### 1. Let the 1401 app write the stick

Do this first, exactly as §3b step 4 says:

```
cd <the kit folder>\06-tools
finish-efi.bat --wifi D:
```

### 2. Lay the stick out for the offline install

```
cd <the kit folder>\08-offline-installer
make-offline-usb.bat 2          <- 2 = your USB stick's disk number
```

Run it as **Administrator**. It:

* saves the stick's `EFI\` and `com.apple.recovery.boot\`
* wipes the stick and lays it out as **GPT with two partitions**:
  * **FAT32, 2 GB**, label `EFI` → `EFI\` + `com.apple.recovery.boot\`
  * **ExFAT, the rest**, label `UNPLUGGED` → the macOS payload + `UnPlugged.command`
* it swaps in the **older (Monterey) recovery image** from `older-recovery/`

> **Why the older recovery?** A **Sonoma-or-later** recovery environment (which
> Sequoia's is) does not allow mounting FAT32 or ExFAT volumes at all — so it cannot
> see the payload partition. Monterey's can. This is UnPlugged's own documented
> workaround, and `older-recovery/` holds exactly that image:
>
> ```
> macrecovery.py download -b Mac-E43C1C25D4880AD6 -m 00000000000000000
> ```
>
> (The board's own "default" recovery for iMacPro1,1 is the **Sequoia** one — the
> same image already in `07-macos-installer`. That is the one that cannot mount
> ExFAT, so it gets swapped out. Verified against Apple's signed chunklist.)

If you would rather test with the recovery that is already on the stick, add
`-KeepCurrentRecovery` to the PowerShell command — but the payload partition will
most likely be invisible to a Sequoia recovery.

*It will ask for the disk number if you do not give one. To find it:*
`diskmgmt.msc` → right-click your USB drive at the bottom → *Properties* → *"Disk N"*.

### 3. Download the macOS payload onto the stick

```
cd <the kit folder>\08-offline-installer
download-macos-files.bat
```

This finds the `UNPLUGGED` volume and runs `fetch-macos-payload.py` against it,
pulling **macOS 15.8.3 (24H241)** straight from Apple's CDN:

```
InstallAssistant.pkg   15.67 GB
InstallInfo.plist      181 B
MajorOSInfo.pkg        1.26 MB
UpdateBrain.zip        4.15 MB
```

**Why its own fetcher and not gibMacOS:** gibMacOS downloads with `requests`, which
is not installed on a plain Python 3 — so `download-macos-files.bat` would fail with
a `ModuleNotFoundError` on the Ryzen PC. `fetch-macos-payload.py` uses only the
standard library, so there is nothing to install.

**It resumes, and it checks the size.** A connection that dies mid-stream raises no
error — the server just closes the socket, and a naive downloader calls that
"finished". This fetcher compares the downloaded size against Apple's own
`Content-Length` after every pass and resumes until it matches, so a half-finished
file can never be mistaken for a complete one.

**If the download is interrupted**, just run `download-macos-files.bat` again. It
will say *"is incomplete — re-downloading"* and continue from the last byte it has.
**Do not delete the `.part` file** — that is the partial data.

### If the download is interrupted

## Booting it

1. Plug the stick into the Ryzen PC and boot it.
2. OpenCore → boot the macOS recovery.
3. In the recovery environment: **Utilities → Terminal**.
4. Run:

   ```
   /Volumes/UNPLUGGED/UnPlugged.command
   ```

5. It finds `InstallAssistant.pkg`, expands it, builds the full
   *"Install macOS Sequoia.app"* and launches it. **Leave the Terminal open.**
6. The installer now uses the local payload. **No internet needed.**
7. Choose the target disk, and use **"Erase All Content and Settings"**
   (see §3c of `START-HERE.md` — do not pick a targeted partition erase).

If UnPlugged offers more than one way to get the installer, pick
**"Fully expand InstallAssistant.pkg"** — it is the slowest but it cannot pick the
wrong macOS version.

## If something goes wrong

| Symptom | What to do |
|---|---|
| The `UNPLUGGED` volume is not listed in UnPlugged | The recovery could not mount ExFAT. Confirm the recovery is the Monterey one in `monterey-recovery\`, and that the ExFAT cluster size is 256 KB or smaller. |
| UnPlugged cannot find `InstallAssistant.pkg` | Check the download actually landed in `%UNPLUGGED%\gibMacOS\...`. |
| "This version of macOS is not authorized for installation" | You grabbed a Beta or Apple-Silicon build. Re-run gibMacOS with `-c publicrelease` (the default above does this). |
| The installer still tries to download | UnPlugged did not finish building the app. Re-run it and read the task list it prints. |
| Nothing works | Fall back to the network path: `finish-efi.bat --wifi` plus the phone-hotspot / tethering fallbacks in §2 of `START-HERE.md`. |

## Files here

| File | What it is |
|---|---|
| `UnPlugged-main/UnPlugged.command` | corpnewt's offline-installer builder — the actual tool |
| `UnPlugged-main/README.md` | UnPlugged's own documentation (read this if you want the details) |
| `make-offline-usb.ps1` / `.bat` | Lays the stick out as FAT32 + ExFAT and swaps the recovery image |
| `download-macos-files.bat` + `fetch-macos-payload.py` | Pulls the macOS payload onto the UNPLUGGED volume. Standard library only, resumable, size-verified |
| `older-recovery/` | The older (Monterey) BaseSystem.dmg + chunklist — the recovery that can mount ExFAT |

## Licences

* **UnPlugged** — MIT (corpnewt).
* **gibMacOS** — MIT (corpnewt).
* The macOS payload itself is Apple's, downloaded from Apple's own CDN, and is
  subject to Apple's licence. It is not redistributed in this kit.
