# AGENTS.md — Hackintosh (AMD) project rules

Project root: `C:\Projects\hackintosh-amd` (Lenovo / Windows host).
The **Ryzen PC** is a separate machine reached only over SSH from here.

> **Start with [HANDOVER.md](HANDOVER.md).** It is the context summary for
> anyone picking this project up: what the machine is, what currently works
> and how it is verified, where every piece lives, the tools to run, the open
> items with their diagnosis, and — most usefully — **the dead ends, so they
> are not repeated**. These rules are the constraints that summary assumes.

## Rule 1 — the external USB stick is a fallback, never the experiment surface

`MACOSOC` (the stick's FAT32 ESP, ~2 GB) must stay in a **known-good, GPU-free
state at all times**, so it can always boot macOS even when the internal SSD is
mid-experiment.

**Never write these to the stick's `config.plist`:**

- `NVRAM.Add → 7C436110-… → boot-args` GPU values: `nvfb=1`, `nvaccel=1`,
  `nvfbheads=4`, `-nvkmsnosmooth`, `amfi_get_out_of_my_way=0x1`, `amfi=0x80`,
  `nvrmsettle=10000`, `ipc_control_port_options=0`
- `csr-active-config` (leave the stick's existing value alone)
- `Kernel.Quirks.ResizeGpuBars` / `ResizeAppleGpuBars`
- anything the 1401 app writes that arms the GPU

The stick's baseline boot-args are the dormant string:

```
-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff
```

`-v` (verbose) **stays on everywhere** — the user's explicit decision, so a
future boot failure can be diagnosed from the screen. Do not remove it from
either ESP to "clean up" the boot screen.

**All GPU driver experiments belong on the internal SSD ESP (`disk0s1`).**
Never "just try it on the stick" — a GPU-armed boot freezes at `EXITBS:START`
and auto-reboots, which strands the machine.

### Safeguards that must exist

- Baseline copies of the stick's `EFI\BOOT\config.plist` and `EFI\OC\config.plist`
  in `C:\Projects\hackintosh-amd\_work\safe-baseline\` **and** on the stick's own
  data partition (`/Volumes/MACOS-SETUP/safe-baseline/`).
- Restore on the Lenovo (stick plugged in here):
  `06-tools\restore-stick-safe.ps1`
- Restore on the Mac (stick plugged in there):
  `/Volumes/MACOS-SETUP/safe-baseline/restore-stick-safe.sh`

After any macOS launch that may have let the 1401 app re-arm the stick,
verify the stick's `boot-args` contain no `nvfb=1`; restore if they do.

### Why this rule exists

The 1401 app rewrites `boot-args` in **every** OpenCore it finds, on **every**
macOS launch. It re-armed the GPU args on the stick more than once, which is
what caused repeated freeze/reboot loops.

## Rule 2 — the internal SSD is the experiment surface

`disk0s1` holds a second OpenCore copy. GPU work (driver install, `nvfb=1`,
`csr-active-config=0x0A43`, BAR quirks) goes there. Touching it needs the
privileged step, run by the user:

```
sudo fsck_msdos -y /dev/disk0s1
sudo mount_msdos /dev/disk0s1 /tmp/efi
```

### The working GPU configuration (verified working 2026-12-05)

`boot-args` on the internal SSD, exactly as upstream's 1401 wants them:

```
-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4
-nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0
nvrmsettle=10000
```

with `csr-active-config = 0x0A43`, `SecureBootModel = Disabled`,
`Kernel → Block` = `com.apple.iokit.IONDRVSupport` / Exclude, and
`NVRAM → Delete` = `boot-args`, `ForceDisplayRotationInEFI`,
`csr-active-config`, **`nullmoth-remove`**. Result on this machine:
GTX 1650, VRAM 4 GB, Metal 3, 1920x1080.

### The internal SSD's picker layout (deliberate)

`Misc → Boot → HideAuxiliary` is **true** on the internal SSD's config.
Consequence: OpenCore hides the auxiliary entries — the macOS **recovery**
entries (both `Recovery 15.8.3` on the internal SSD and the external
`Macintosh HD (external)` from the stick's `com.apple.recovery.boot` folder)
and `Reset NVRAM`. The picker shows only:

- `Macintosh HD` — the auto-scanned macOS 15 on the internal SSD
- `macOS 15 (internal SSD)` — our custom entry, same target, same Preboot
  UUID, as a deterministic fallback
- `1401: Remove NVIDIA driver` and `1401: Start once without NVIDIA driver`

Press **Spacebar** at the picker to switch to Extended Mode and see every
entry, including the recovery ones — nothing is actually removed.

**Do not set `Misc → Security → ScanPolicy` to 3 (or 0x3).** With the lock
bits set and no allow-list, OpenCore scans nothing, and a custom entry still
needs its partition handle ("Locate the device handle in the list of partition
handles (ignore it if missing)") — so *both* the auto-scanned macOS entry and
the custom one vanish and the picker shows only the tools. `ScanPolicy = 0`
(no lock bits → everything is scanned) is correct; `HideAuxiliary` is the key
that hides the recovery entries.

The **stick's** config keeps `ScanPolicy = 0` and its full picker — it is the
fallback and stays untouched (Rule 1). If the internal SSD ever fails to
boot, the recovery path is the stick's picker.

## Rule 3 — macOS host quirks that have already cost time

- **Never run `python3` on the Mac.** It is only the Xcode Command Line Tools
  stub and triggers a multi-GB download. Use `plutil` / `PlistBuddy` there.
  Python is fine on the Lenovo.
- The stick boots OpenCore via the **fallback path** `\EFI\BOOT\BOOTX64.EFI`,
  so OpenCore loads **`EFI\BOOT\config.plist`** — not `EFI\OC\config.plist`.
  Patch both; the `BOOT` one is the one that actually takes effect.
- OpenCore writes its boot log to the ESP root as `opencore-<date>.txt`.
  That log is the ground truth for what OpenCore scanned, which entry was
  chosen, and which device path a macOS entry used.
- `nvram boot-args=…` from inside macOS does not persist reliably; use the
  config's `NVRAM.Add` + `NVRAM.Delete` mechanism.
- `Kernel → Block` only works on Boot-KC kexts (e.g. `IONDRVSupport`);
  blocking `/Library/Extensions` kexts is a no-op.
- `SSDT-HPET.aml` on the stick is **plain ASL source text**, not compiled AML.
  OpenCore rejects it ("Invalid Parameter"). It is disabled in the config;
  a real compiled AML is still missing for Darwin 21 recovery.

### The Wi-Fi driver split (read before touching Wi-Fi)

The dongle is a Realtek RTL8188EUS, USB ID **0bda:8179**.

**The final, working arrangement (verified 2026-12-06): the VENDOR Realtek
driver on BOTH ESPs.** The native Airport kext is a documented dead end and is
installed nowhere.

- **Both ESPs** inject `RtWlanU.kext` + `RtWlanU1827.kext` (`EFI/OC/Kexts` +
  `Kernel → Add`) and the machine runs the vendor stack in
  `/Library/Application Support/WLAN/` (its layout is below). Result: `en1`
  is the dongle, the network service is called "802.11n NIC", it takes a DHCP
  address, and it **re-connects by itself after an unattended cold boot** —
  no password typed, nobody logged in.
- **Never install the native `RTL8188EAirport.kext` next to the vendor kext.**
  Two IO80211 providers on one adapter = device access conflicts. It is kept
  in `05-wifi/kexts/` for reference only — not in any EFI and not in
  `/Library/Extensions`.
- The old custom root daemon `/Library/LaunchDaemons/com.mcode.wifi.plist`
  (script `~/mcode-wifi-daemon.sh`) is **parked**
  (`com.mcode.wifi.plist.disabled-<timestamp>`): the Realtek `osx` shim never
  receives scan results, so it can never associate. Do not re-enable it.
- The app lives at
  `/Library/Application Support/WLAN/StatusBarApp.app`; the copy in
  `/Users/pk/StatusBarApp` is an old leftover and is harmless.
- Apple's own Wi-Fi stack does not own this adapter: `networksetup
  -listpreferredwirelessnetworks en1` answers "en1 is not a Wi-Fi interface"
  and `networksetup -setairportnetwork` fails with "All Wi-Fi network services
  are disabled". The macOS Wi-Fi menu stays greyed — the vendor menu-bar app
  is the UI. That is the accepted state.

### Native driver status (verified 2026-12-06) — it does NOT attach at boot

Facts, not guesses:

- With the dongle plugged in **before** boot the driver never attaches: no
  `wlan0`, no `Wi-Fi` network service, the Wi-Fi toggle stays greyed, and the
  driver log is empty. Reproduced on every boot of the internal SSD config.
- The driver attaches only when the dongle is re-plugged **after** the driver
  has started (`AirportItlwm::init` + `LogIdentifier:wlan0`). That worked
  once on 2026-12-06 at 10:29 and did **not** reproduce on a later replug, so
  it is not a reliable procedure.
- The kext is fine: the firmware blob `rtl8188eufw.bin` is **embedded** in the
  kext binary (offset 386128, 15262 bytes) — no separate firmware file is
  needed. The personality `RTL8188EUSWrapper_Realtek` matches
  `idVendor 3034` / `idProduct 33145` / `bInterfaceNumber 0` /
  `bConfigurationValue 1`, which is exactly this dongle.
- macOS 15 `kmutil` has **no `uninstall` subcommand**. Use `kmutil unload -b
  <bundle-id>` to stop a kext and `kmutil rebuild` to rebuild the auxiliary
  collection. The bundle id is `io.github.zekri.RTL8188EAirport`.
- Consequence: the native driver was **abandoned**. The internal SSD was
  reverted to the vendor driver — `06-tools/mcode-revert-wifi.sh` restores the
  internal SSD's `config.plist.bak-nativewifi-*` — and the auto-connect now
  works on **both** ESPs. Do not go back down this road: it is a dead end that
  was walked to the end.

### The vendor driver's install layout (the real cause of "it forgets")

The Realtek stack is **not** a plain driver + a menu bar app. The app, the
privileged helper and the saved networks only work when they sit in the
vendor's own layout, which was missing on this machine:

```
/Library/Application Support/WLAN/StatusBarApp.app   the app (wpa_supplicant + UnPref inside)
/Library/Application Support/WLAN/RtWlanHelper        root, mode 4755 (setuid)
/Library/Application Support/WLAN/ProfilesList.plist  the saved networks  <-- THE FILE THAT WAS MISSING
/Library/Application Support/WLAN/wifiUtility.plist   the scan cache
/Library/Application Support/WLAN/profile1x.rtl       the generated wpa profile
/Library/LaunchDaemons/Wlan.SoftwareDaemon.plist     runs the helper (root)
/Library/LaunchAgents/WlanAC.plist                    runs the app at login
```

- The app shells out with `sudo` to
  `…/StatusBarApp.app/Contents/MacOS/wpa_supplicant -Dosx -ien1 -c…/WLAN/profile1x.rtl`,
  to `killall -c wpa_supplicant`, `ifconfig`, and
  `kextload /Library/Extensions/RtWlanU.kext`; it talks to the helper daemon
  over `/var/tmp/com.realtek.utility.daemon.socket`.
- The app writes a profile to `/tmp/555.plist`; the **root helper** promotes it
  into `ProfilesList.plist`. Without the helper in place with root rights the
  save silently fails — the app asks for the password on every boot and
  forgets it. That was the real bug, not the driver and not the profile.
- The profile format (from the app's own file):
  `{"<SSID>": {Channel, NetworkType, Password, PreferrAuth_Encry, profilesState}}`.
- The vendor's own uninstaller (`StatusBarApp.app/Contents/Resources/Uninstall.command`)
  documents the layout above — it removes `/Library/Application Support/WLAN`
  and `/Library/LaunchAgents/Wlan*.plist`.
- The app's own preference file is one level deeper:
  `/Library/Application Support/WLAN/com.realtek.utility.wifi/wifiUtility.plist`
  (it holds `Last Network`, `StatusBarAppLanguage`, …) and the per-adapter RF
  state sits next to it as `<mac-without-colons>rfoff.rtl`
  (e.g. `d03745c888d5rfoff.rtl`).
- **The saved networks live in `com.realtek.utility.wifi/ProfilesList.plist`
  and that file is an `NSKeyedArchiver` plist, not a plain dictionary.** A
  hand-written `{"<SSID>": {…}}` plist is silently ignored: the app loads an
  empty table, logs `ERROR!! LastNetStack(<SSID>)/Profile() mismatch` and
  asks for the password on every boot. Let the app write the file itself
  (join once in its dialog) — then it contains the archived table and
  `setDefaultProfileState:: <SSID> , State:1`, which is what makes the app
  re-join by itself at the next login.
- **Who does what at runtime** (verified 2026-12-06):
  - `RtWlanHelper` is a **root `LaunchDaemon`** — it starts during boot,
    reads the archived store and associates the dongle. This is what makes
    the network come up by itself; no login and no app interaction needed.
  - `StatusBarApp` is a **user `LaunchAgent`** — the GUI (scan, join, the
    Profiles window). It starts at login.
  - Our old `com.mcode.wifi` daemon is **parked**
    (`com.mcode.wifi.plist.disabled-*`): it fought the vendor supplicant and
    could never associate on its own. Do not re-enable it.
  - `sudo` on the Mac is password-protected again — the temporary
    `NOPASSWD` rule used while fixing this was removed at the end.
- Three install traps, all hit on 2026-12-06:
  1. `cp -R` of the app bundle **breaks its code signature**
     (`a sealed resource is missing or invalid`, `bAppSigned=0`). Re-sign it:
     `sudo codesign --force --deep --sign - "<app>"`.
  2. A `LaunchAgent` whose `StandardOutPath` points at `/var/log` fails with
     `last exit code = 78: EX_CONFIG` — launchd cannot create the file as the
     user. Put the logs in `~/Library/Logs/`.
  3. The `com.realtek.utility.wifi` directory must exist and be writable by the
     user, or the app aborts on startup.
- The app's own log is the ground truth for what it decides. Useful lines:
  `EnableClientUtility::_lastNetStack lastObject]=<SSID>`,
  `ERROR!! LastNetStack(<SSID>)/Profile() mismatch`,
  `UpdateAssociatedNetwork :: missing connection item ( <SSID> )`,
  `initWifiProfile:[VALID]/[DEFAULT] CurrentDefaultProfile=…`,
  `ApplyTheProfileAndTryToConnect`, `WatchDog set default profile and reload`.
- The app's `wpa_supplicant` shim **cannot associate on its own**: it requests a
  100 ms scan and the driver never reports scan results back, so the link
  stays `Unauthorized`. The app's own scan/join path is what works. Hence the
  daemon's supplicant approach cannot be the auto-connect mechanism — the
  saved profile plus the helper is.



### Working on the Mac while it has no network

The Mac is reachable only over SSH (`10.103.143.113`), so when the dongle
does not attach it is unreachable. Two channels that do not need SSH:

- **Paste relay** — the Mac gets internet through the phone's USB tethering
  (it sits behind the phone's NAT, so SSH still will not work, but the Mac can
  reach the internet). Scripts are posted to `https://paste.rs` and the Mac
  fetches and runs them; the script uploads its own output and prints the URL.
  Helpers: `06-tools/mcode-remote-diag.sh`, `06-tools/mcode-up.sh`.
- **The USB stick** — its exFAT data partition (`/Volumes/MACOS-SETUP` on the
  Mac) carries scripts in and reports out. The stick lives in the **Mac**, so
  the Lenovo has no `E:` drive any more; stage files with `scp` instead.
  Staged files live on the stick: `mcode-up.sh`, `mcode-revert-wifi.sh`,
  `mcode-native-wifi-reload.sh`, `mcode-remote-diag.sh`.
- **Verification** — `06-tools/mcode-up.sh` also mounts the internal SSD's
  ESP (it finds the EFI partition itself, does not assume `disk0s1`) and
  copies the newest `opencore-*.txt` log, which is the ground truth for what
  OpenCore loaded. The offline equivalent is `06-tools/verify-all.py`
  (86 checks over the stick, the baselines, the cached internal-SSD config
  and the repo; run it with `python 06-tools/verify-all.py` on the Lenovo
  with the stick plugged in).


## Rule 4 — the NullMoth "driver off" flag

The NVRAM variable `7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove`
makes the driver stay **off** on every boot:

- `nvrm_driver_off()` (upstream `kexts/NVRMFB/nvrm_off.h`) returns true when
  `-nvoff` is in boot-args, **or** when that NVRAM flag is set, **or** when the
  boot guard tripped (2 starts without a display).
- With the driver off, NVRMFB only publishes the *firmware* raster
  (`NVRMFB: driver off - firmware framebuffer 1280x1024 rowbytes 5120 in BAR2
  lights the screen`) — the card shows up as the **5 MB** basic framebuffer with
  no Metal, even though all four `com.nullmoth.*` kexts are loaded and the card
  is claimed.
- The flag is set by the picker's `1401: Remove NVIDIA driver` / `Start once
  without NVIDIA driver` tools and is **not** cleared when the driver is
  reinstalled. A leftover flag silently disables the driver.

Check and clear it:

```
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove   # prints 1 = driver is off
sudo nvram -d 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove
```

Permanent fix (what upstream 1401 does): keep `nullmoth-remove` in
`NVRAM → Delete → 7C436110-…` of the **internal SSD's** config, so OpenCore
removes the flag at every boot. Keep it out of the stick's config, so the
stick's removal tools still work.

Two more facts from the same investigation:

- **The driver on + the card hidden = a boot that never finishes.** With
  `nv_disable=1` in boot-args the card never appears to the driver, and the
  driver's hold ("wait for the GPU") is only released by the card appearing.
  The `auto-go: go(2) in 100000 ms` fallback covers the other case only
  ("card is there but BAR1 is not placed"). So a boot with the driver enabled
  but the card hidden hangs in verbose output forever. The stick's fallback
  args therefore carry `-nvoff` as well as `nv_disable=1`: the driver stays
  off, the files stay installed, and the fallback boot is immediate. The
  internal SSD's config deletes `nullmoth-remove`, so its boots run with the
  driver on and the card visible.
- `Kernel → Block` (Exclude) for `com.apple.iokit.IONDRVSupport` is **not
  possible on macOS 15.8.3**: that kext lives in the sealed
  `SystemKernelExtensions.kc`, not in the BootKC, so OpenCore logs
  `Prelinked blocker (Exclude) … - Unsupported`. It does not matter: with the
  driver on, the driver's own `NVRMFBClaim` holds the IOFramebuffer match
  category and blocks `IONDRVFramebuffer` itself.
- OpenCore only writes its boot log to the ESP root when the ESP's FAT is
  clean. macOS writing to the ESP (`.fseventsd`, the 1401 app editing
  `config.plist`) leaves it dirty and the next boot produces **no log**. Run
  `fsck_msdos -y /dev/diskNsX` after unmounting the ESP before a boot whose
  log matters.

## Rule 5 — scripts and file hygiene

- All shell scripts: **UTF-8 without BOM, LF line endings**. BOM breaks `bash`;
  CRLF breaks `sed` and Apple tooling.
- The user types commands by hand on the Mac: keep commands short, stage
  scripts on the Mac, prefer one short line over long typed strings.
- On the Lenovo, `Remove-Item` / permanent deletes are blocked by policy. Use
  `rm -- "path"` or Python `shutil`. Move/rename is fine.
- Windows PowerShell 5.1: no `&&` / `||`. Use separate statements and check
  `$LASTEXITCODE`.
- All shell scripts written to disk must be verified for **no BOM** and **no CRLF**
  before being handed to the user.

## Rule 6 — scope

- The 929 GB volume (APFS format) is **deferred** until the user asks. Do not
  touch it.
- Do not schedule polling reminders or background checks; act only on user
  messages.
- macOS is licensed for Apple hardware only. NullMoth is PolyForm Noncommercial.
- Do not edit the stick for GPU values (Rule 1) even if it seems convenient or
  the change is "just a test".

## Reference: how to reach the Mac

```
# Lenovo -> Mac over SSH (base64 transport, BOM/LF safe)
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Projects\hackintosh-amd\06-tools\macssh.ps1" -Script "<local>.sh"

# copy a file Lenovo -> Mac
scp -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes "<local>" pk@10.103.143.113:/Users/pk/<name>

# quick state probe
ssh -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes pk@10.103.143.113 "sysctl -n kern.bootargs; cat /Library/NullMoth/driver-version; kextstat | grep -i nullmoth"
```

Wi‑Fi credentials live on the **Mac** (`/Users/pk/mcode-kit/wifi-connect.txt`)
and on the **stick** (`/Volumes/MACOS-SETUP/wifi-connect.txt`) — never print
the password value in replies. There is no `E:` drive on the Lenovo any more
(the stick sits in the Mac); the Lenovo's copy was deleted after the
credential purge.
