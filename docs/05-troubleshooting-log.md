# 05 — The troubleshooting log

Chronological, with the dead ends kept in. Most of the value of this
repository is in what did **not** work.

---

## 2026-11-10 · First boot

**Symptom.** Black screen after the OpenCore picker.

**What was checked.** `opencore-<date>.txt` on the ESP root (the ground
truth), `-v` verbose output on the screen, the AMD patch set in
`03-amd-patches/`, and the kext list in `02-kexts/`.

**Result.** The AMD kernel patches need `AMFIPass.kext` under Apple's
kernel integrity checks, and the AMD-specific boot-args. With both in place
the machine reached the installer.

**Lesson.** `-v` on every boot configuration, forever. It is the only
channel that works when the screen is the problem.

## 2026-11-30 → 2026-12-04 · The offline installer

The macOS 15.8.3 payload was fetched once and put on the stick
(`08-offline-installer/`), so the installation itself needs no internet.
`make-offline-usb.ps1` + `macos-menu.sh` build and boot it.

## 2026-12-05 · The GPU: five failures in one day

| # | Symptom | Diagnosis | Fix |
|---|---|---|---|
| 1 | 5 MB display, 1280×1024, no Metal | macOS does not know the card | install NullMoth |
| 2 | freeze at `EXITBS:START`, auto-reboot | GPU-armed boot with this driver family | keep the **stick's** OpenCore GPU-free (`nv_disable=1 -nvoff`) and always have it to fall back to |
| 3 | boot-args keep reverting | the 1401 app rewrites **every** OpenCore on the machine | put `boot-args` in `NVRAM → Delete`, verify by reading the config back from the ESP |
| 4 | driver 3.1 freezes | upstream bug | NullMoth **3.2** |
| 5 | all four kexts loaded, card claimed, **still** a 5 MB display | a stale NVRAM flag `nullmoth-remove` made `nvrm_driver_off()` return true | `sudo nvram -d …:nullmoth-remove` **and** add it to `NVRAM → Delete` so it can never come back |

After #5: GTX 1650, 4 GB, Metal 3, 1920×1080.

**Dead end worth recording.** `Kernel → Block` of
`com.apple.iokit.IONDRVSupport` cannot work on macOS 15.8.3 — that kext
lives in the sealed `SystemKernelExtensions.kc`, so OpenCore logs
`Prelinked blocker (Exclude) … Unsupported`. It is unnecessary anyway: the
driver's own IOFramebuffer claim blocks `IONDRVFramebuffer` by itself.

## 2026-12-06 · The Wi-Fi, all day

### 09:10 – 11:00 · the native Airport kext

The plan was to replace the vendor stack with
`github.com/zexry619/RTL8188EAirport`, a real IO80211 provider, so macOS
would keep the password in the keychain and show the adapter in the Wi-Fi
menu.

Installed correctly (EFI `Kexts` + `Kernel → Add`, vendor kexts dropped).
It **loads** (`kmutil showloaded` → `io.github.zekri.RTL8188EAirport
(0.9.10)`) but never **attaches**: no `wlan0`, no `Wi-Fi` network service,
the toggle stays greyed, the driver log is empty. A physical replug *after*
the driver started made it attach once (10:29); a reboot lost it again, and
a second replug did nothing.

**Dead ends tested and rejected:**

* *"The kext is installed twice (OpenCore + `/Library/Extensions`)."* — The
  install script only ever wrote it into the EFI. There is no AuxKC copy.
* *"The firmware blob is missing."* — `rtl8188eufw.bin` is **embedded** in
  the kext binary at offset 386128. Verified byte-for-byte.
* *"The USB mapping is wrong."* — `ioreg -p IOUSB` shows the dongle
  enumerating cleanly: `idVendor = 3034`, `idProduct = 33145`.

### 11:00 · the machine went offline and the remote channel had to be rebuilt

With no Wi-Fi the Mac is unreachable over SSH. Three channels were built:

* **paste relay** — the phone's USB tethering gives the Mac internet (it
  sits behind the phone's NAT, so SSH still fails) and `https://paste.rs`
  carries scripts in and reports out.
* **the USB stick** — its exFAT data partition (`/Volumes/MACOS-SETUP` on the
  Mac, `E:` on the Lenovo) carries scripts in and reports out.
* **passwordless sudo** — one line in `/etc/sudoers.d/` so the agent could
  work on the Mac without a password in every command. **Removed again at
  the end of the session.**

### 11:48 – 12:07 · the vendor layout, decoded

`strings` on the app and the helper, plus the vendor's own
`Uninstall.command`, gave the install layout and the profile format (see
[04-wifi-realtek.md](04-wifi-realtek.md)). The layout was installed:
`/Library/Application Support/WLAN/` with the app, the helper setuid root,
the two launch jobs, and the app's own preference directory.

### 11:53 – 12:31 · the profile table that was never found

With the app installed and running, the app still said:

```
ERROR!! LastNetStack(Pro 5G)/Profile() mismatch
UpdateAssociatedNetwork :: missing connection item ( Pro 5G )
```

Everything that could be a store was tried:

| Tried | Result |
|---|---|
| SSID as the top-level key | mismatch |
| `RealtekProfiles` / `WiFiProfiles` / `ProfilesList` as the top-level key | mismatch |
| `profilesState` = 1, 2, 3, 4 | mismatch |
| the profile nested under the BSSID (`023561553303`) | mismatch |
| the file in 8 directories (`/Library/Application Support/…`, the app bundle's `Contents`, `Contents/MacOS`, `Contents/Resources`, `/var/tmp`, `/Library/Preferences`, `~/Library/…`, `~`) | mismatch |
| restarting only the helper after changing the store | no effect — **the app caches the table, so the app has to be restarted** |
| the app's own `WiFiUserDefaults` file, with the profile under three different keys | mismatch |

The app dumps its own preference file at every startup, which is how the
layout and the aux path became visible at all.

### 12:31 · the moment it worked

The user typed the password into the app's **own** join dialog. The app's log
showed the full vendor sequence running for the first time — `storeWiFiProfile`,
`ApplyTheProfileAndTryToConnect`, `WirelessAssoc(): WPA/WPA2`,
`setDefaultProfileState::Pro 5G , State:1` — and the store appeared at
`com.realtek.utility.wifi/ProfilesList.plist`, 2263 bytes, **an
`NSKeyedArchiver` plist**.

Everything hand-written had been a plain dictionary, and the app silently
ignored every one of them.

### 12:32 – 12:34 · the proof

```
12:32:12  sudo shutdown -r now
12:34:27  SSH answers by itself — no password typed, nobody logged in
en1       : inet 10.103.143.113   status: active
GPU       : GTX 1650, 4 GB, Metal 3      (the same boot)
```

**Auto-connect: solved.**

---

## Cross-cutting lessons

1. **Read the application's own log.** Every hard-won fact in this project
   came from the app's log or the helper's log, never from the GUI.
2. **"Silently ignored" is the worst failure mode.** A file that exists, has
   the right name and passes `plutil -lint` can still be unreadable. Check
   the *format*, and prefer letting the program write its own data.
3. **A file the program owns should be written by the program.** Every
   hand-written variant failed; the program's own output worked immediately.
4. **Look for the vendor's own uninstaller.** It is a configuration
   specification in disguise.
5. **Keep the fallback working at all times.** The GPU-free OpenCore on the
   USB stick is the reason the machine was never bricked.
6. **Type no quotes on a phone keyboard.** Smart quotes turn
   `grep -E 'inet |^[a-z0-9]+:'` into a shell that waits forever at `quote>`.
   Write commands without quote characters.
7. **Verify against the machine, not against the intention.** Read the
   config back off the ESP, read the kext list out of the kernel, read the
   address out of `ifconfig`. Every fix in this project was confirmed that
   way, and twice the "obvious" cause turned out to be wrong.
