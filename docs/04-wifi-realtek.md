# 04 — Wi-Fi: the Realtek RTL8188EUS

The dongle is a **Realtek RTL8188EUS** (`0bda:8179`), 2.4 GHz only. macOS
has no driver for it; the vendor's own stack is the only way to use it.

The complaint that started all of this:

> click the dongle icon → "Pro 5G by Wi-Fi is not connected"; click the
> network → it asks for the password. **Every time, after every reboot.**

This is the whole story, including the long wrong turn.

---

## Part 1 — the stack, and why it needs a specific layout

Realtek's "Wireless Network Utility" is **not** a driver plus a menu bar
app. It is three parts that only work together, in one specific layout:

```
/Library/Application Support/WLAN/StatusBarApp.app      the app (wpa_supplicant + UnPref inside)
/Library/Application Support/WLAN/RtWlanHelper           root, mode 4755 (setuid)
/Library/Application Support/WLAN/ProfilesList.plist     → the real store (see below)
/Library/Application Support/WLAN/profile1x.rtl          the generated wpa profile
/Library/Application Support/WLAN/com.realtek.utility.wifi/wifiUtility.plist
                                                         the app's own prefs ("Last Network", language)
/Library/Application Support/WLAN/com.realtek.utility.wifi/<mac>rfoff.rtl
                                                         per-adapter RF state
/Library/LaunchDaemons/Wlan.SoftwareDaemon.plist        runs the helper as root, at boot
/Library/LaunchAgents/WlanAC.plist                       runs the app at login
```

* The app talks to the helper over the Mach port
  `com.realtek.utility.daemon.cfport` and to its own `wpa_supplicant` over
  `/var/tmp/com.realtek.utility.statusbar.socket`.
* The helper owns the profile table (`initWifiProfiles`, `storeWiFiProfile`)
  and the association (`setApplyProfileInfo`, `WirelessAssoc`).
* The vendor's own `Uninstall.command` (inside the app bundle) documents the
  layout — it removes `/Library/Application Support/WLAN` and
  `/Library/LaunchAgents/Wlan*.plist`.

**Our machine had none of it.** The app and the helper sat in
`~/StatusBarApp`, the helper was mode `700` owned by the user (no setuid
bit), and `/Library/Application Support/WLAN/` did not exist. The app could
therefore neither load nor save a profile: it asked for the password on
every boot, and the password was never stored anywhere.

## Part 2 — the wrong turn: the native Airport kext

`github.com/zexry619/RTL8188EAirport` (v0.9.10) is a **real IO80211
provider** — it attaches to Apple's own stack, so macOS would store the
password in the keychain and show the adapter in the Wi-Fi menu. That is
exactly what was wanted.

It was installed properly (EFI `Kexts` + `Kernel → Add`), the firmware blob
is embedded in the kext binary (offset 386128 — nothing to install), and its
personality matches the dongle exactly:

```
RTL8188EUSWrapper_Realtek   idVendor 3034   idProduct 33145
                           bInterfaceNumber 0   bConfigurationValue 1
```

And it still did not work:

| Event | Result |
|---|---|
| boot with the dongle already plugged | no driver log, no `wlan0`, no `Wi-Fi` service, the toggle stays greyed |
| replug the dongle **after** the driver started (10:29) | `AirportItlwm::init` + `LogIdentifier:wlan0` — it attached |
| reboot (10:34) | back to "no attach" |
| replug again (10:38) | nothing |

The driver needs the dongle to enumerate *after* it has started, and even
that did not reproduce. **The native kext is in the repo (`05-wifi/kexts/`)
for reference, but it is not in use.** The `kmutil showloaded` line
`io.github.zekri.RTL8188EAirport (0.9.10)` with no interface is the
fingerprint of this failure.

Two false hypotheses that were tested and thrown away along the way:

* *"The kext is loaded twice (OpenCore **and** `/Library/Extensions`), so the
  two instances fight."* — **false**: the install script only ever wrote it
  into the EFI. There is no AuxKC copy.
* *"The firmware blob is missing."* — **false**: `rtl8188eufw.bin` (15262 B)
  is embedded in the kext binary.

## Part 3 — the actual fix

1. Install the vendor stack in its own layout (`06-tools/mcode-install-wlan.sh`).
2. Re-sign the app bundle: `cp -R` breaks the seal
   (`a sealed resource is missing or invalid`, `bAppSigned=0`).
3. Give the helper root rights: `chown root:wheel` + `chmod 4755`.
4. Create `com.realtek.utility.wifi/` owned by the user, or the app aborts.
5. Give the LaunchAgent a **user-writable** log path
   (`~/Library/Logs/`, not `/var/log` — launchd fails with `EX_CONFIG`).
6. **Let the app write the profile itself**: join once in its dialog and type
   the password. The app stores the network in
   `com.realtek.utility.wifi/ProfilesList.plist`.

### The trap that cost the most: the store is an archive

`ProfilesList.plist` is an **`NSKeyedArchiver`** plist (2263 bytes,
`$archiver = NSKeyedArchiver`, the SSID stored as `NS.keys`/`NS.objects`
pairs). A hand-written `{"<SSID>": {…}}` dictionary is accepted by
`plutil`, written to disk, and then **silently ignored** by the app:

```
EnableClientUtility::_lastNetStack lastObject]=Pro 5G, count=1
ERROR!! LastNetStack(Pro 5G)/Profile() mismatch
UpdateAssociatedNetwork :: missing connection item ( Pro 5G )
```

Six layouts were tried before the answer was visible in the app's own log:
SSID at the top level; `RealtekProfiles` / `WiFiProfiles` as the top-level
key; `profilesState` = 1/2/3/4; the profile nested under the BSSID; the
file in eight different directories; and mirrored copies for the helper.
**All of them failed, for the same reason: the app could not parse a plain
dictionary, and it never said so.**

Once the app wrote the file itself, the trail became:

```
storeWiFiProfile:: addSSID:Pro 5G, CurrentDefaultProfile=Pro 5G
winCtrl_inputPasswordAndLink::BSSID: 023561553303
setApplyProfileInfo::Case 3
ApplyTheProfileAndTryToConnect ===>
[CYC] ApplyTheProfileAndTryToConnect(): stopWpaSupplicant!
WirelessAssoc(): WPA/WPA2
Disconnected => Connected
UpdateAssociatedNetwork:: Pro 5G [3] ==> [3]      ← the connection item exists
setDefaultProfileState::Pro 5G , State:1          ← the default profile is set
```

## Part 4 — who connects the machine

| Who | When | What |
|---|---|---|
| `RtWlanHelper` (root, `LaunchDaemon`) | **at boot** | reads the saved profile and associates — this is why the network comes up by itself, before anybody logs in |
| `StatusBarApp` (user, `LaunchAgent`) | at login | the GUI: scan, join, the Profiles window |
| OpenCore | at boot | injects `RtWlanU` / `RtWlanU1827` |

Our own `com.mcode.wifi` daemon is **parked**
(`/Library/LaunchDaemons/com.mcode.wifi.plist.disabled-20261206-123533`). It
ran `wpa_supplicant` with the same profile, but the Realtek `osx` shim
**cannot associate on its own** — it asks the driver for a 100 ms scan, the
driver never reports the results back, and the link stays `Unauthorized`
forever:

```
EAPOL: Supplicant port status: Unauthorized
EAPOL: KEY_RX entering state NO_KEY_RECEIVE
EAP: EAP entering state DISABLED
```

## Verification

```bash
# the adapter and the link
ifconfig en1 | grep -E 'inet |status'
networksetup -listallnetworkservices      # "802.11n NIC" is the Realtek one

# the profile store (must be an NSKeyedArchiver plist; the app rewrites it,
# so the byte count changes — 2286 bytes at the last check)
sudo plutil -p "/Library/Application Support/WLAN/com.realtek.utility.wifi/ProfilesList.plist" | head -3

# the app's own decisions
tail -40 ~/Library/Logs/WlanAC.err.log | grep -i -e ApplyTheProfile -e WirelessAssoc -e mismatch
```

The end state, proven by a cold reboot on 2026-12-06:

```
12:32:12  sudo shutdown -r now
12:34:27  SSH answers by itself — nobody logged in, no password typed
en1       : inet 10.103.143.113   status: active
GPU       : GTX 1650, 4 GB, Metal 3      (the same boot)
```

> OpenCore's own log of that boot is in the repository as evidence:
> **[docs/evidence/](evidence/README.md)** — it shows the internal SSD's
> configuration booting, `nullmoth-remove` being deleted, the GPU boot-args
> reaching the kernel, and the vendor Realtek driver being injected.


## Note on the macOS Wi-Fi menu

With the Realtek driver the adapter is **not** an AirPort device, so macOS's
own Wi-Fi menu stays empty and `networksetup -setairportnetwork` always
fails with *"All Wi-Fi network services are disabled"*. The network itself
is up and automatic; the menu is the vendor app's job. The native Airport
kext would have fixed that, but it does not attach at boot (Part 2).
