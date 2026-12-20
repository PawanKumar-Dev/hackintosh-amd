# Hackintosh (AMD) — macOS 15.8.3 on a Ryzen 5 1600

A complete, working macOS installation on **AMD hardware that Apple never
supported**, with **GPU acceleration on a GTX 1650** and **Wi-Fi that
reconnects by itself after every reboot** — both verified on the machine, not
hoped for.

This repository is the kit **and** the record: the EFI, the kexts, the
installer payload, the scripts, and a chronological account of every failure
on the way, so that the next person does not have to repeat them.

> macOS is licensed for use on Apple hardware only. Nothing here changes
> that. NullMoth is PolyForm Noncommercial. See [Licensing](#licensing).

---

## The machine

| | |
|---|---|
| CPU | AMD Ryzen 5 1600 (Zen, 6 cores / 12 threads) |
| Motherboard | ASUS PRIME A320M-K (AM4, B450-family) |
| GPU | NVIDIA GeForce GTX 1650 (TU117) — driven by **NullMoth 3.2** |
| Ethernet | Realtek RTL8111 (kext `RealtekRTL8111`) |
| Wi-Fi | Realtek RTL8188EUS USB dongle, `0bda:8179` |
| Storage | 240 GB SATA SSD (macOS, `disk0`), 1 TB USB stick (fallback + installer payload) |
| RAM | 8 GB DDR4 (1333 MHz) |
| macOS | **15.8.3 Sequoia**, SMBIOS `MacPro7,1`, SMBIOS version 2.1 |
| Bootloader | **OpenCore 1.0.8 RELEASE** |

## The working reference

Verified on the machine, 2026-12-06:

```
Chipset Model : NVIDIA GeForce GTX 1650
VRAM (Total)  : 4 GB
Metal Support : Metal 3
Resolution    : 1920 x 1080 (1080p FHD)

en1           : inet 10.103.143.113   status: active      ← joined by itself, no prompt
boot-args     : -v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4
                -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
                ipc_control_port_options=0 nvrmsettle=10000
csr           : 0x0A43
```

Two ESPs, deliberately different:

| | internal SSD `disk0s1` | USB stick `MACOSOC` |
|---|---|---|
| role | the machine | GPU-free fallback + installer payload |
| GPU | **on** (NullMoth) | **off** (`nv_disable=1 -nvoff`) |
| Wi-Fi | vendor Realtek driver | vendor Realtek driver |
| boot-args | the block above | `-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff` |
| `NVRAM → Delete` | `boot-args, ForceDisplayRotationInEFI, csr-active-config, nullmoth-remove` | the same **without** `nullmoth-remove` (so the 1401 removal tools still work) |
| `HideAuxiliary` | `true` (compact picker) | `false` (full picker) |

---

## Where to start

| I want to… | read |
|---|---|
| **pick this project up cold** | **[HANDOVER.md](HANDOVER.md)** — the context summary: the machine, the verified state, where everything lives, the rules, the tools, the open items and the dead ends |
| build the machine from scratch | **[START-HERE.md](START-HERE.md)** — the full build order, the installer payload, **§3d: every pitfall that cost us the most time**, what needs the internet and what does not |
| understand the hardware and the AMD specifics | **[docs/01-hardware-and-build.md](docs/01-hardware-and-build.md)** |
| understand the OpenCore configuration | **[docs/02-opencore-configuration.md](docs/02-opencore-configuration.md)** |
| understand the GPU work (the 5 MB display, the driver-off flag, the BAR ceiling) | **[docs/03-gpu-nulmoth.md](docs/03-gpu-nulmoth.md)** |
| understand the Wi-Fi work (and the fix that finally worked) | **[docs/04-wifi-realtek.md](docs/04-wifi-realtek.md)** |
| learn from the failures, in order | **[docs/05-troubleshooting-log.md](docs/05-troubleshooting-log.md)** |
| use the scripts | **[docs/06-tools-reference.md](docs/06-tools-reference.md)** |
| read the whole chronicle | **[PROJECT-HISTORY.md](PROJECT-HISTORY.md)** |
| build the same kit on a **second machine** (an Intel X1 Carbon) | **[10-thinkpad-x1-carbon/](10-thinkpad-x1-carbon/)** — its own OpenCore build, the scripts that produce it, and the plan |
| know the rules of the road | **[AGENTS.md](AGENTS.md)** |
| see the screens | **[docs/screenshots/](docs/screenshots/README.md)** |

## Repository layout

| Folder | What is in it |
|---|---|
| `01-bootloader/` | OpenCore 1.0.8 RELEASE + DEBUG, the SSDTs |
| `02-kexts/` | the kernel extensions that are loaded, plus the ones that are deliberately not |
| `03-amd-patches/` | AMD kernel patches (`patches-beta.plist`, `patches-master.plist`) and when to use them |
| `04-usb/` | USBToolBox + the Windows-side USB map tool |
| `05-gpu-nvidia/` | the NullMoth driver and the 1401 app, with checksums |
| `05-wifi/` | the Realtek driver, the vendor StatusBarApp, and the native Airport kext (not in use — see the docs) |
| `06-tools/` | every script used to build, install, repair and verify this machine |
| `07-macos-installer/` | the recovery installer payload |
| `08-offline-installer/` | the offline install path (no internet during the install) |
| `09-final-configs/` | the **live** `config.plist` files of both ESPs, read back from the machine and checksum-verified |
| `_preserve/` | untouched copies of the ESP and of the driver package |
| `_work/` | scratch — git-ignored, except the two `safe-baseline/` copies of the stick's config, which are tracked on purpose (Rule 1's safeguard) |
| `docs/` | the compiled documentation, OpenCore's own boot logs (`docs/evidence/`) and the session screenshots |

---

## The three findings that cost the most time

**1. The driver was never the problem — the installation was.**
The Realtek "Wireless Network Utility" is a three-part system (a GUI app, a
setuid helper and a store of saved networks) that only works when it sits in
`/Library/Application Support/WLAN/` with the helper owned by root. Ours was
in `~/StatusBarApp` with a `700` helper, so the app had nowhere to save the
network and asked for the password on every boot. Installing it correctly —
and letting the app write its own profile store — fixed "it forgets every
reboot" in one reboot.

**2. A profile file the app cannot parse is worse than no file at all.**
The store is an `NSKeyedArchiver` plist. A hand-written `{"SSID": {…}}`
dictionary is accepted by `plutil`, written to disk, and then **silently
ignored** by the app, which logs `Profile() mismatch` and prompts anyway. Six
different hand-written layouts were tried before the answer was visible in the
app's own log.

**3. A 5 MB display is a configuration problem, not a driver problem.**
With NullMoth installed and all four kexts loaded, the card still showed as
the basic framebuffer — because a stale NVRAM flag (`nullmoth-remove`) makes
the driver stay off by design. The fix belongs in
`NVRAM → Delete`, so the flag can never survive a boot.

## Licensing

* macOS is licensed for use on Apple-branded hardware. Installing it on
  non-Apple hardware is not authorised by Apple, and this repository does not
  change that.
* The NullMoth NVIDIA driver is **PolyForm Noncommercial** — noncommercial use
  only.
* OpenCore and the kexts are open source under their own licences; the
  release archives and checksums are in `SHA256SUMS.txt`.
* The Wi-Fi credentials in this project are personal to the machine they were
  taken from and are not published here.

---

## One folder, everything in it

This repository is the single home of the whole project. Everything that used
to sit in loose folders under `C:\Projects` now lives here:

```
C:\Projects\hackintosh-amd\          <- this repository (the git repo, published to GitHub)
├── 01-bootloader .. 09-final-configs  the kit that was built and verified
├── 10-thinkpad-x1-carbon\             the ThinkPad X1 Carbon project (Tiger Lake, macOS 15.8)
│   ├── PLAN.md  README.md             the plan and the write-up
│   ├── build-efi.py  map-usb.py       builds the EFI and this machine's USB map, unattended
│   ├── stage-kexts.py  verify-backup.py
│   ├── config-template.plist          the ThinkPad configuration with placeholder serials
│   └── BACKUP-VERIFICATION.txt        the proof that the Ryzen stick's backup is sound
├── 90-local-kit\                      LOCAL ONLY - git-ignored, never published
│   ├── ryzen-pc-bundle\               the original pre-organisation kit snapshot
│   ├── macos-payload-offline\         the 14.9 GB macOS payload copy
│   ├── ssdtcheck\                     the ACPI tables the 1401 app generates
│   ├── ryzentosh-first-day\           the first day's preflight artefacts
│   └── thinkpad-efi\                 the built ThinkPad EFI (it holds this laptop's SMBIOS serials)
└── _work\  _preserve\                scratch and preserved originals (git-ignored)
```

**Backing up the project is now one folder.** `C:\Projects\hackintosh-amd` holds
the kit, the documentation, the ThinkPad project and the local-only extras; the
published part is the git repository itself.

Two things deliberately stay out of the published tree: `90-local-kit\` (it holds
this laptop's SMBIOS serials and a 14.9 GB payload that GitHub would refuse) and
the Wi-Fi credential file, which is git-ignored.

