# Session screenshots — 2026-12-06

Photographs of the Mac's screen during the session that finally solved the
"it forgets the Wi-Fi on every reboot" problem. They are here so that the
next person can *see* the symptoms instead of guessing at them.

The machine is the Ryzen PC; the photographer is standing at it with a phone,
so some frames are soft-focused photographs of a terminal rather than screen
captures. That is deliberate: it is what the actual debugging looked like.

| # | Time | What it shows |
|---|---|---|
| 01 | 09:10 | macOS Recovery, the installer's **Wi-Fi Network** step (WPA2-PSK password prompt). The credentials file on the stick is plain text, so running it as a shell script produces a syntax error. |
| 02 | 09:41 | Recovery Terminal: `networksetup -setairportnetwork` → **"All Wi-Fi network services are disabled"** — the Realtek adapter is not an AirPort device, so Apple's own tooling can never drive it. |
| 03 | 09:45 | The vendor's **StatusBarApp** menu during the install: `USB-WiFi: On`, `Turn USB-WiFi Off`, `✓ Pro 5G` with a padlock and signal bars, `Join Other Network…`, `WPS… ⌘W`, `Open Wireless Utility… ⌘O`. |
| 04 | 09:46 | Install phase (session frame). |
| 05 | 09:47 | The installer's Network pane: **Preferred Networks → Pro 5G / WPA2 Personal**, a password field and an `Apply` button. |
| 06 | 09:54 | **"The software was installed."** — macOS 15.8.3 is on the internal SSD. |
| 07 | 10:14 | First boot of the new system (session frame). |
| 08 | 10:14 | System Settings → Wi-Fi: *"…Turn on Wi-Fi then choose a network to join."* The greyed toggle that started the whole complaint. |
| 09 | 10:19 | `kmutil showloaded` → the native kext `io.github.zekri.RTL8188EAirport (0.9.10)` **is** loaded; `ioreg` shows `nullmoth-guard-off-this-boot = No`; the network services are `Built-in Serial Port (0)`, `Ethernet`, `802.11n NIC` — there is **no `Wi-Fi` service**, which is why the toggle is greyed. |
| 10 | 10:24 | `ioreg -p IOUSB` → the dongle is there and healthy: `idVendor = 3034` (0x0BDA), `idProduct = 33145` (0x8179), `USB Vendor Name = "Realtek"`. |
| 11 | 10:24 | The same, plus a `log show --predicate …` whose quote was never closed — the shell sits at `quote>`. The phone keyboard had turned `'` into a curly quote. |
| 12 | 10:26 | Native-kext phase (session frame). |
| 13 | 10:32 | `log show` → `AirportItlwm::init` and `LogIdentifier:wlan0`: after a **physical replug**, the native driver finally attached. |
| 14 | 10:37 | Replug test (session frame). |
| 15 | 10:40 | `kernelmanagerd: Received kext load notification: io.github.zekri.RTL8188EAirport` and `kernelmanager_helper: Could not find: Did not find identifier … in helper`; `ifconfig -l` shows **no `wlan0`**. The kext loads, the interface never appears. |
| 16 | 10:49 | `kmutil uninstall` → **"Unknown option '-b'"**. macOS 15 has no `uninstall` subcommand; it is `unload`, plus `kmutil rebuild`. |
| 17 | 11:09 | `mcode-up.sh` on the Mac: report saved onto the stick, *no internet* (so the paste upload fails), the daemon started, `en1` added — and the EAPOL lines say `Unauthorized`. |
| 18 | 11:12 | The app's own log: `EnableClientUtility::_lastNetStack lastObject]=Pro 5G` followed by **`ERROR!! LastNetStack(Pro 5G)/Profile() mismatch`**. The app knows the network but has no profile for it. |
| 19 | 11:16 | `ifconfig en1` prints its **usage message** — `en1` is not an interface name on this boot. The interface has to be discovered, not guessed. |
| 20 | 11:23 | zsh stuck at **`pipe pipe quote>`** — the smart-quote trap again. The fix for every command typed by phone: no quote characters at all. |
| 21 | 11:26 | The same `ifconfig` usage message, plus the daemon log with the old `Unauthorized` / `EAP … DISABLED` lines. |
| 22 | 11:27 | The desktop with the vendor's **dongle icon** in the menu bar — the StatusBarApp is running and can see the adapter. |
| 23 | 11:32 | The successful manual join: `inet 10.103.143.113`, `status: active`. From here the Mac is reachable over SSH again. |
| 24 | 11:35 | Terminal after the join (session frame). |
| 25 | 11:35 | The dock (session frame). |
| 26 | 11:35 | The menu bar: the dongle icon next to the Wi-Fi symbol (session frame). |
| 27 | 11:37 | The vendor's menu bar icon (session frame). |
| 28 | 11:37 | The join dialog: *"Select the network you want to join"* with `Pro 5G`, a lock and a signal icon — and a **`Profiles`** button, which turns out to be the profile editor that saves the network. |
| 29 | 11:43 | The temporary passwordless-sudo rule being written (`base64 -D \| sudo tee /etc/sudoers.d/pk-nopasswd`) so the Agent could work on the Mac without the password in every command. It was removed again at the end of the session. |
| 30 | 12:26 | The app menu again — **`Open Wireless Utility… ⌘O`** is the entry to the profile table. |
| 31 | 12:27 | The join dialog with the network selected. |
| 32 | 12:28 | The password entered; `Join` becomes active. |
| 33 | 12:30 | `Join` armed — the moment the profile was finally saved by the app itself. |
