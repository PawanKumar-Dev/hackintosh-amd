# HANDOVER — Hackintosh (AMD) · macOS 15.8.3 on a Ryzen 5 1600

**Read this file first.** It is the context summary for anyone (or any
agent) picking this project up: what the machine is, what currently works,
where every piece lives, the rules that must not be broken, the tools to run,
and — most importantly — **the dead ends, so nobody repeats them**.

Everything here was verified on the machine. The long-form evidence lives in
the linked documents; this file is the map.

---

## 1. What this project is

macOS 15.8.3 Sequoia running on **AMD hardware**, with:

* **GPU acceleration** on a GTX 1650 via the **NullMoth** driver (4 GB,
  Metal 3, 1920×1080);
* **Wi-Fi that reconnects by itself** after every reboot, with no password
  prompt, using the Realtek RTL8188EUS dongle (`0bda:8179`);
* **two OpenCore installations** — one on the internal SSD (the real
  machine) and one on a USB stick (a GPU-free fallback that always boots).

Nothing here is theoretical: every claim below was measured on the machine
and is reproducible with the commands shown.

---

## 2. The machine

| Part | Choice | Notes |
|---|---|---|
| CPU | AMD Ryzen 5 1600 | Zen, 6c/12t, **no iGPU** |
| Board | ASUS PRIME A320M-K | AM4 |
| GPU | NVIDIA GeForce GTX 1650 (TU117) | driven by **NullMoth 3.2** |
| Ethernet | Realtek RTL8111 | `RealtekRTL8111.kext` |
| Wi-Fi | Realtek RTL8188EUS USB dongle `0bda:8179` | 2.4 GHz only |
| Storage | 240 GB SATA SSD (`WDS240G2G0A`) | macOS lives here, `disk0`, ESP = `disk0s1` |
| Storage | 1 TB USB stick | `MACOSOC` (2.1 GB FAT32 = OpenCore) + `MACOS-SETUP` (998 GB exFAT = installer payload + tools) |
| RAM | **8 GB** DDR4 (1333 MHz) | `sysctl -n hw.memsize` → 8 589 934 592 — the machine has 8 GB, not 16; the earlier "16 GB" in this repo was wrong and is now corrected |
| macOS | 15.8.3 Sequoia, build 24H241 | SMBIOS `MacPro7,1`, SMBIOS 2.1 |
| Bootloader | OpenCore 1.0.8 RELEASE | `01-bootloader/` |

---

## 3. The verified end state

```bash
# the GPU
system_profiler SPDisplaysDataType | grep -E 'Chipset|VRAM|Metal|Resolution'
#   Chipset Model : NVIDIA GeForce GTX 1650
#   VRAM (Total)  : 4 GB
#   Metal Support : Metal 3
#   Resolution    : 1920 x 1080 (1080p FHD)

# the Wi-Fi (en1 is the Realtek dongle, the service is called "802.11n NIC")
ifconfig en1 | grep -E 'inet |status'
#   inet 10.103.143.113 netmask 0xffffff00 broadcast 10.103.143.255
#   status: active
networksetup -getinfo "802.11n NIC"

# the kernel configuration in effect
sysctl -n kern.bootargs
#   -v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4
#   -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
#   ipc_control_port_options=0 nvrmsettle=10000
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove   # must NOT exist
nvram nullmoth-nv-ok                                              # 1

# what is loaded
kmutil showloaded --list-only | grep -i -e nullmoth -e rtwlan
#   com.realtek.driver.RtWlanU (1830.32.b27)
#   com.nullmoth.NVRMFB / NVRM / NVRMAGDC / NVAccel (3.2)
```

**Wi-Fi, proven twice.** On 2026-12-06 at 12:32 the machine was cold-booted
and came back online **by itself** at 12:34 — no password, no login. On
**2026-12-07 at 20:06** it was rebooted again unattended; the root
`RtWlanHelper` rewrote the profile store at 20:07 and `en1` was already up
at 10.103.143.113, with the GPU at 4 GB / Metal 3. The helper does the
associating; the app is only the UI.

**The two ESPs, deliberately different:**

| | internal SSD `disk0s1` | USB stick `MACOSOC` |
|---|---|---|
| role | the machine | GPU-free fallback + installer payload |
| GPU | **on** (NullMoth) | **off** (`nv_disable=1 -nvoff`) |
| Wi-Fi | vendor Realtek driver | vendor Realtek driver |
| `csr-active-config` | `0x0A43` | `0x0A77` |
| `NVRAM → Delete` | incl. **`nullmoth-remove`** | **without** it, so the 1401 removal tools work |
| `HideAuxiliary` | `true` (compact picker) | `false` (full picker) |
| `ScanPolicy` | `0` | `0` |
| AMD patches | 25 = `patches-master.plist` | 25 = `patches-master.plist` |

The live copies of all four configs are in **`09-final-configs/`** ✓.

**Second pass (2026-12-06, 15:2x–16:0x IST):** the stick's two **live** configs were
hashed on the machine and came back **byte-identical** to the repo's copies
(`stick-OC.plist` `3e613e9e…`, `stick-BOOT.plist` `a7983f7a…`) — the 1401 app
had not rewritten them, so the repo is in sync with the stick. The stick's live
boot-args are still the dormant GPU-free string, so Rule 1 holds. The four repo
configs were then cross-checked field by field (`06-tools/check-configs.py`):
**0 failures**.

The **internal SSD** was then verified the same way, with the ESP mounted
(`06-tools/deep-verify-mac.sh`): the live `EFI/OC/config.plist` hashes to
`7b9f55b2…` and `EFI/BOOT/config.plist` to `333c6287…` — **byte-identical** to
`09-final-configs/internal-OC.plist` / `internal-BOOT.plist`. The OpenCore log
of the running boot (`opencore-2026-12-08-140721.txt`, now in
`docs/evidence/`) confirms it independently: *"Loaded configuration of 47697
bytes"* — the size of the repository's copy.

---

## 4. Where everything lives

**On the machine (the Ryzen PC):**

```
/Library/Application Support/WLAN/                  the vendor Wi-Fi stack
    StatusBarApp.app/                              the GUI (scan / join / Profiles)
    RtWlanHelper                                   root, mode 4755 (setuid)
    ProfilesList.plist                             symlink -> the real store below
    profile1x.rtl                                  the generated wpa profile
    com.realtek.utility.wifi/
        ProfilesList.plist                         THE saved network (NSKeyedArchiver!)
        wifiUtility.plist                          "Last Network", language
        <mac>rfoff.rtl                             per-adapter RF state
/Library/Extensions/                               the NullMoth kexts (AuxKC)
/Library/LaunchDaemons/Wlan.SoftwareDaemon.plist   runs the helper as root, at boot
/Users/pk/Library/LaunchAgents/WlanAC.plist        runs the app at login
/Users/pk/StatusBarApp/                            the OLD app copy - harmless, can be deleted
```

**The USB stick:** `MACOSOC` (FAT32, boots OpenCore) + `MACOS-SETUP` (exFAT:
the macOS installer payload, the tools, the safe-baseline copies).

**In the repository:**

```
01-bootloader/            OpenCore 1.0.8 RELEASE + DEBUG, the SSDTs
02-kexts/                 the kexts to load (+ the ones NOT to load)
03-amd-patches/           patches-master.plist (25, USE THIS) / patches-beta.plist
04-usb/                   USBToolBox + the Windows USB map tool
05-gpu-nvidia/            the NullMoth package and the 1401 app (+ SHA256SUMS)
05-wifi/                  the Realtek driver, the vendor StatusBarApp, the native kext (not used)
06-tools/                 every script (see §6)
06-tools/session-2026-12-06/   the diagnostic scripts from the Wi-Fi session, with a map
07-macos-installer/       the recovery installer payload
08-offline-installer/     the offline install path (no internet needed)
09-final-configs/         the four LIVE config.plist files + how to apply them
docs/01..06               the deep dives (hardware, OpenCore, GPU, Wi-Fi, log, tools)
docs/evidence/            OpenCore's own logs: the newest boot, the one before it, and the boot that reconnected by itself
docs/screenshots/         35 captioned photographs of the sessions
docs/releases/v1.0.0.md   the release notes
10-thinkpad-x1-carbon/    the second machine: an Intel Tiger Lake X1 Carbon, its own
                          OpenCore build, the scripts that build it and its USB map,
                          and the plan - the built EFI itself stays local (it carries
                          that laptop's SMBIOS serials)
90-local-kit/              LOCAL ONLY, git-ignored: the pre-organisation kit bundle,
                          the 14.9 GB macOS payload copy, the ACPI tables the 1401 app
                          generates, the first day's artefacts and the built ThinkPad EFI
PROJECT-HISTORY.md        the full chronicle, §8c = the "About This Mac" investigation
AGENTS.md                 the rules of the road
START-HERE.md             the build guide
```

---

## 5. The rules that must not be broken

1. **The USB stick stays GPU-free.** Never put GPU boot-args, `csr-active-config`
   changes or `nullmoth-remove` handling into the stick's config. It is the
   known-good fallback that always boots. Restore it with
   `06-tools/restore-stick-safe.ps1` if it ever drifts.
2. **`nullmoth-remove` must stay in the internal SSD's `NVRAM → Delete`.**
   That stale flag makes `nvrm_driver_off()` return true, and the card then
   shows up as the 5 MB basic framebuffer even with all four kexts loaded.
   It is the single most confusing failure in this project.
3. **`-v` stays in every boot-args.** Verbose boot is the only diagnostic
   channel when the screen is the problem.
4. **Never install the native `RTL8188EAirport.kext` alongside the vendor
   driver.** Two IO80211 providers on one adapter = device-access conflicts.
   It is in `05-wifi/kexts/` for reference only; it does not attach at boot.
5. **The stick's configs must be patched in pairs** (`EFI/OC` *and*
   `EFI/BOOT`) — the stick boots through `\EFI\BOOT\BOOTX64.EFI`, so
   `EFI/BOOT/config.plist` is the one that actually takes effect.
6. **No credential ever goes into the repository** (it is public). The
   offline installer reads its Wi-Fi values from `wifi-credentials.txt` next
   to the script, and that file is git-ignored.
7. **Unmount and fsck the ESP after you mount it.** OpenCore only writes its
   boot log when the FAT is clean; a mounted or dirty ESP means the next boot
   produces **no log** — and the log is the ground truth for what OpenCore
   loaded. `sudo diskutil unmount /dev/disk0s1 && sudo fsck_msdos -y /dev/disk0s1`.

---

## 6. Working on the Mac

**SSH from the Lenovo** (the Mac's address is DHCP — check with
`ipconfig getifaddr en1` if it changes):

```powershell
ssh -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes pk@10.103.143.113 "<command>"
scp -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes "<local>" pk@10.103.143.113:/Users/pk/<name>
powershell -NoProfile -ExecutionPolicy Bypass -File "06-tools\macssh.ps1" -Script "<local>.sh"
```

**`macssh.ps1` transports a script as base64** — use it for anything with
quotes or `sudo`.

**If the Mac has no network** (the usual case while debugging Wi-Fi):

* *the USB stick* carries scripts in (`/Volumes/MACOS-SETUP`) and reports out;
* the *paste relay* — the Mac gets internet through the phone's USB
  tethering (behind the phone's NAT, so SSH still fails) and
  `https://paste.rs` carries scripts in and reports out.

**`sudo` over a non-interactive SSH session cannot prompt.** If a root
operation is needed, either

* run it in the Mac's own Terminal (the password prompt works there), or
* install a temporary rule and remove it afterwards:

```
# on the Mac, in its own Terminal
echo cGsgQUxMPShBTEwpIE5PUEFTU1dEOiBBTEwK | base64 -D | sudo tee /etc/sudoers.d/pk-nopasswd
sudo chmod 440 /etc/sudoers.d/pk-nopasswd
# ... work ...
sudo rm /etc/sudoers.d/pk-nopasswd
```

**Do not run `python3` on the Mac** — it is only the Xcode Command Line Tools
stub and triggers a multi-gigabyte download. Use `plutil` / `PlistBuddy`
there. Python 3.12 on the Lenovo is fine.

**Scripts must be UTF-8 without BOM and LF** — a BOM breaks bash, CRLF breaks
`sed` and Apple's tooling.

**Commands typed on a phone keyboard**: no quote characters at all —
smart quotes turn `grep -E 'inet |…'` into a shell that waits forever at
`quote>`.

---

## 7. The tools (what to run for what)

| Task | Command |
|---|---|
| verify the whole project (86 checks, needs the stick) | `python 06-tools/verify-all.py` |
| verify a fresh clone renders and works | `python 06-tools/verify-clone.py <clone>` |
| verify a published release against its tag | `python 06-tools/verify-release.py <clone>` |
| cross-check the four configs in `09-final-configs/` | `python 06-tools/check-configs.py` |
| check the build guide still covers every pitfall | `python 06-tools/verify-guide.py` |
| check that the docs agree with the repository | `python 06-tools/verify-consistency.py` |
| build the ThinkPad's EFI and its USB map | `python 10-thinkpad-x1-carbon/build-efi.py` and `python 10-thinkpad-x1-carbon/map-usb.py` |
| fingerprint the internal SSD's live ESP (root) | `sudo sh /Users/pk/mcode-kit/deep-verify.sh` (script in `06-tools/deep-verify-mac.sh`) |
| mount the internal SSD's ESP | `sudo fsck_msdos -y /dev/disk0s1 && sudo mount_msdos /dev/disk0s1 /private/tmp/efi` |
| release it again (so OpenCore can log) | `sudo diskutil unmount /dev/disk0s1` |
| read OpenCore's own log of the last boot | `ls -t /private/tmp/efi/opencore-*.txt \| head -1` (after mounting) |
| install the vendor Wi-Fi stack correctly | `bash 06-tools/mcode-install-wlan.sh` (on the Mac) |
| revert the internal SSD to the vendor driver | `bash 06-tools/mcode-revert-wifi.sh` (on the Mac) |
| diagnose the native driver | `bash 06-tools/mcode-native-wifi-diag.sh` |
| reload a kext after a change | `sudo kmutil unload -b <bundle-id> && sudo kmutil load -b <bundle-id>` |

Note: **macOS 15 has no `kmutil uninstall`** — the subcommand is `unload`,
and `kmutil rebuild` rebuilds the auxiliary collection.

---

## 8. What "green" means

* `python 06-tools/verify-all.py` → **86 passed / 0 failed**
* `python 06-tools/verify-clone.py` → **0 failures / 0 warnings**
* `python 06-tools/verify-release.py` → **0 failures**
* `python 06-tools/check-configs.py` → **0 failures**
* `python 06-tools/verify-guide.py` → **0 failures** — the build guide
  (`START-HERE.md`) still covers every pitfall in its §3d list, names only files
  that exist, and quotes the numbers the repository actually has.
* `python 06-tools/verify-consistency.py` → **0 failures** — every number in
  every markdown file still matches the repository, and the published release
  body agrees with it.
* the ThinkPad EFI: `python 10-thinkpad-x1-carbon/build-efi.py` → **ocvalidate
  passes with no issues** (OpenCore 1.0.8, MacBookPro16,2, 24 kexts, 7 SSDTs).
* the machine checks in §3 → GPU 4 GB / Metal 3, `en1` with an address after
  an unattended cold boot, `nullmoth-remove` absent, the driver-off guard
  happy.
* **all four live configs are byte-identical to `09-final-configs/`** — the
  internal SSD's two were hashed with the ESP mounted
  (`7b9f55b2…` / `333c6287…`), the stick's two without root
  (`3e613e9e…` / `a7983f7a…`). The repository holds the configuration that is
  really running.

**The credential purge is proven by a fresh clone**: **every commit in the
clone scanned, 0 hits**, working tree clean, `origin/main == HEAD`. The release's two source
archives contain exactly the tracked files of the tag — the tag was
moved to the clean tip, so the published release ships the same tree as the
repository: the scratch scripts and the `__pycache__` are gone. The only
`_work/` files left are the two baseline copies in `_work/safe-baseline/`,
which are deliberate — they are Rule 1's safeguard. Every blob of the tag
(every blob) and every member of both published archives was scanned for
the password: **0 hits**.

---

## 9. Open items (parked, with the diagnosis so it is not re-done)

| Item | State |
|---|---|
| **"About This Mac" opens nothing** | Diagnosed, **not fixed** — issue #1. The Apple-menu item launches *System Information*, which **intermittently crashes with `EXC_BAD_ACCESS`/SIGBUS inside the kernel's `io_registry_entry_from_path`**, reached from `AppleSystemInfo`'s "is the memory upgradeable" query. A/B proof: it works on the GPU-free stick (screenshot 34) and crashes on the internal SSD, so the trigger is the **active** NullMoth driver registering its PCI service. Remaining candidates: WhateverGreen's GPU path rewriting, NullMoth's own registration, the `nvfb`/`nvaccel` args. **Workaround: System Settings → General → About, or `system_profiler`.** |
| BAR1 ceiling | the firmware offers only a 64 MB BAR1 (`nvAllocVram … REFUSED`). Enabling **Above 4G Decoding** + **Resizable BAR** in the BIOS would lift it. |
| Darwin 21 recovery | still needs a real compiled `SSDT-HPET.aml`; the macOS 15.8.3 recovery entry is hidden behind Spacebar in the picker. |
| 929 GB volume | the stick's `MACOS-SETUP` exFAT partition is to be APFS — **deferred on purpose** so the installer payload stays put. |
| HiDPI | 1920×1080 @ 60 Hz; HiDPI modes not configured. |
| Driver version | NullMoth 3.2 is installed and stable; upstream keeps moving. |
| Wi-Fi password | the repository was purged of it, but it was public for a few hours — **rotate it at the router**. |

---

## 10. Dead ends — do not try these again

* **The native `RTL8188EAirport` kext as the primary driver.** It loads, it
  matches the dongle's personality exactly, and it still does not attach when
  the dongle is plugged in before boot. Only a replug *after* the driver
  started made it attach, once, and it did not reproduce.
* **"The kext is loaded twice (OpenCore + `/Library/Extensions`)"** — it was
  never in `/Library/Extensions`; the install script only writes the EFI.
* **"The firmware blob `rtl8188eufw.bin` is missing"** — it is *embedded* in
  the kext binary at offset 386128.
* **"The USB mapping is wrong"** — `ioreg -p IOUSB` shows the dongle
  enumerating cleanly (`idVendor 3034`, `idProduct 33145`).
* **The extra AMD kernel patches** (`laobamac` thread patch, a second
  `probeBusGated`) were removed on the suspicion that they corrupted memory.
  They were a **coincidence**: the crash survived the change with identical
  faulting frames. The removal is kept (the live set now matches the
  recommended 25), but it fixed nothing.
* **"the crash stopped, therefore it is fixed"** — the crash is
  *intermittent*. Compare the faulting frames of the new report with the old
  one before believing a fix.
* **Our own `com.mcode.wifi` daemon** (`wpa_supplicant` + a saved profile):
  the Realtek `osx` shim never receives scan results, so it can never
  associate. It is parked as `com.mcode.wifi.plist.disabled-*`.
* **Hand-writing the profile store.** It is an **`NSKeyedArchiver`** plist;
  a plain dictionary passes `plutil -lint`, is written, and is then silently
  ignored by the app (`Profile() mismatch`). Let the app write it.
* **`fsck_msdos` against a still-mounted ESP.** A plain `umount` can fail with
  *"Resource busy"*; the `fsck_msdos` that follows then runs in `NO WRITE`
  mode and leaves the FAT **marked dirty** — and OpenCore will not write a
  log on the next boot. Unmount with `sudo diskutil unmount /dev/disk0s1`
  first, then `sudo fsck_msdos -y /dev/disk0s1`.

---

## 11. The documentation map

| I want to… | read |
|---|---|
| see the machine and the verified state | `README.md`, this file |
| build the machine from scratch | `START-HERE.md` — and its **§3d**, the pitfall checklist that keeps a new builder out of every trap we hit |
| understand the hardware and the AMD specifics | `docs/01-hardware-and-build.md` |
| understand the OpenCore configuration | `docs/02-opencore-configuration.md` |
| understand the GPU work | `docs/03-gpu-nulmoth.md` |
| understand the Wi-Fi work | `docs/04-wifi-realtek.md` |
| learn from the failures, in order | `docs/05-troubleshooting-log.md` |
| use the scripts | `docs/06-tools-reference.md` |
| see the screens | `docs/screenshots/README.md` (35 images) |
| read the whole chronicle | `PROJECT-HISTORY.md` |
| know the rules | `AGENTS.md` |
| see OpenCore's own boot logs (the running boot and the boot that reconnected by itself) | `docs/evidence/` |

---

## 12. If you are picking this up now

1. `git clone` this repository and read **this file**, then `AGENTS.md`.
2. Bring the machine up: it boots from the internal SSD by default. If it
   boots from the USB stick instead, the GPU is off (1280×1024) — that is the
   fallback, not the intended state; reboot and choose the internal drive.
3. Check the state with the commands in §3, or `06-tools/verify-all.py`.
4. Read `PROJECT-HISTORY.md` §6 and §8c before changing anything Wi-Fi or GPU
   related — every mistake in this project is written down there with the
   evidence.
5. If you touch a config: patch **both** `EFI/OC` and `EFI/BOOT`, keep the
   two ESPs different in the ways §3 lists, and re-verify.
6. If you mount an ESP to look at it, **unmount and fsck it again**
   (Rule 7) — otherwise the next boot leaves no log behind.

**Published release:** `v1.0.0` →
<https://github.com/PawanKumar-Dev/hackintosh-amd/releases/tag/v1.0.0>
