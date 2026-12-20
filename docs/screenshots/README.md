# Session screenshots — 2026-12-06

Photographs of the Mac's screen during the session that finally solved the
"it forgets the Wi-Fi on every reboot" problem. They are here so that the
next person can *see* the symptoms instead of guessing at them.

The machine is the Ryzen PC; the photographer is standing at it with a phone,
so these are photographs of a terminal rather than screen captures. That is
deliberate: it is what the actual debugging looked like.

Click any image to open it full size.

| # | Time | Image | What it shows |
|---|---|---|---|
| 00 | 10-11 | [00-preflight-2026-11-10.png](00-preflight-2026-11-10.png) | the very first day: `preflight.ps1` on the Ryzen PC before anything was built — the machine's identity, its GPT disks and the kit's checksum state |
| 01 | 09:10 | [01-09-10.jpg](01-09-10.jpg) | macOS Recovery, the installer's **Wi-Fi Network** step (WPA2-PSK password prompt). The credentials file on the stick is plain text, so running it as a shell script produces a syntax error. |
| 02 | 09:41 | [02-09-41.jpg](02-09-41.jpg) | Recovery Terminal: `networksetup -setairportnetwork` → **"All Wi-Fi network services are disabled"** — the Realtek adapter is not an AirPort device, so Apple's own tooling can never drive it. |
| 03 | 09:45 | [03-09-45.jpg](03-09-45.jpg) | The vendor's **StatusBarApp** menu during the install: `USB-WiFi: On`, `Turn USB-WiFi Off`, `✓ Pro 5G` with a padlock and signal bars, `Join Other Network…`, `WPS… ⌘W`, `Open Wireless Utility… ⌘O`. |
| 04 | 09:46 | [04-09-46.jpg](04-09-46.jpg) | Install phase (session frame). |
| 05 | 09:47 | [05-09-47.jpg](05-09-47.jpg) | The installer's Network pane: **Preferred Networks → Pro 5G / WPA2 Personal**, a password field and an `Apply` button. |
| 06 | 09:54 | [06-09-54.jpg](06-09-54.jpg) | **"The software was installed."** — macOS 15.8.3 is on the internal SSD. |
| 07 | 10:14 | [07-10-14.jpg](07-10-14.jpg) | First boot of the new system (session frame). |
| 08 | 10:14 | [08-10-14.jpg](08-10-14.jpg) | System Settings → Wi-Fi: *"…Turn on Wi-Fi then choose a network to join."* The greyed toggle that started the whole complaint. |
| 09 | 10:19 | [09-10-19.jpg](09-10-19.jpg) | `kmutil showloaded` → the native kext `io.github.zekri.RTL8188EAirport (0.9.10)` **is** loaded; `ioreg` shows `nullmoth-guard-off-this-boot = No`; the network services are `Built-in Serial Port (0)`, `Ethernet`, `802.11n NIC` — there is **no `Wi-Fi` service**, which is why the toggle is greyed. |
| 10 | 10:24 | [10-10-24.jpg](10-10-24.jpg) | `ioreg -p IOUSB` → the dongle is there and healthy: `idVendor = 3034` (0x0BDA), `idProduct = 33145` (0x8179), `USB Vendor Name = "Realtek"`. |
| 11 | 10:24 | [11-10-24.jpg](11-10-24.jpg) | The same, plus a `log show --predicate …` whose quote was never closed — the shell sits at `quote>`. The phone keyboard had turned `'` into a curly quote. |
| 12 | 10:26 | [12-10-26.jpg](12-10-26.jpg) | Native-kext phase (session frame). |
| 13 | 10:32 | [13-10-32.jpg](13-10-32.jpg) | `log show` → `AirportItlwm::init` and `LogIdentifier:wlan0`: after a **physical replug**, the native driver finally attached. |
| 14 | 10:37 | [14-10-37.jpg](14-10-37.jpg) | Replug test (session frame). |
| 15 | 10:40 | [15-10-40.jpg](15-10-40.jpg) | `kernelmanagerd: Received kext load notification: io.github.zekri.RTL8188EAirport` and `kernelmanager_helper: Could not find: Did not find identifier … in helper`; `ifconfig -l` shows **no `wlan0`**. The kext loads, the interface never appears. |
| 16 | 10:49 | [16-10-49.jpg](16-10-49.jpg) | `kmutil uninstall` → **"Unknown option '-b'"**. macOS 15 has no `uninstall` subcommand; it is `unload`, plus `kmutil rebuild`. |
| 17 | 11:09 | [17-11-09.jpg](17-11-09.jpg) | `mcode-up.sh` on the Mac: report saved onto the stick, *no internet* (so the paste upload fails), the daemon started, `en1` added — and the EAPOL lines say `Unauthorized`. |
| 18 | 11:12 | [18-11-12.jpg](18-11-12.jpg) | The app's own log: `EnableClientUtility::_lastNetStack lastObject]=Pro 5G` followed by **`ERROR!! LastNetStack(Pro 5G)/Profile() mismatch`**. The app knows the network but has no profile for it. |
| 19 | 11:16 | [19-11-16.jpg](19-11-16.jpg) | `ifconfig en1` prints its **usage message** — `en1` is not an interface name on this boot. The interface has to be discovered, not guessed. |
| 20 | 11:23 | [20-11-23.jpg](20-11-23.jpg) | zsh stuck at **`pipe pipe quote>`** — the smart-quote trap again. The fix for every command typed by phone: no quote characters at all. |
| 21 | 11:26 | [21-11-26.jpg](21-11-26.jpg) | The same `ifconfig` usage message, plus the daemon log with the old `Unauthorized` / `EAP … DISABLED` lines. |
| 22 | 11:27 | [22-11-27.jpg](22-11-27.jpg) | The desktop with the vendor's **dongle icon** in the menu bar — the StatusBarApp is running and can see the adapter. |
| 23 | 11:32 | [23-11-32.jpg](23-11-32.jpg) | The successful manual join: `inet 10.103.143.113`, `status: active`. From here the Mac is reachable over SSH again. |
| 24 | 11:35 | [24-11-35.jpg](24-11-35.jpg) | Terminal after the join (session frame). |
| 25 | 11:35 | [25-11-35.jpg](25-11-35.jpg) | The dock (session frame). |
| 26 | 11:35 | [26-11-35.jpg](26-11-35.jpg) | The menu bar: the dongle icon next to the Wi-Fi symbol (session frame). |
| 27 | 11:37 | [27-11-37.jpg](27-11-37.jpg) | The vendor's menu bar icon (session frame). |
| 28 | 11:37 | [28-11-37.jpg](28-11-37.jpg) | The join dialog: *"Select the network you want to join"* with `Pro 5G`, a lock and a signal icon — and a **`Profiles`** button, which turns out to be the profile editor that saves the network. |
| 29 | 11:43 | [29-11-43.jpg](29-11-43.jpg) | The temporary passwordless-sudo rule being written (the base64 payload piped into `sudo tee /etc/sudoers.d/pk-nopasswd`) so the Agent could work on the Mac without the password in every command. It was removed again at the end of the session. |
| 30 | 12:26 | [30-12-26.jpg](30-12-26.jpg) | The app menu again — **`Open Wireless Utility… ⌘O`** is the entry to the profile table. |
| 31 | 12:27 | [31-12-27.jpg](31-12-27.jpg) | The join dialog with the network selected. |
| 32 | 12:28 | [32-12-28.jpg](32-12-28.jpg) | The password entered; `Join` becomes active. |
| 33 | 12:30 | [33-12-30.jpg](33-12-30.jpg) | `Join` armed — the moment the profile was finally saved by the app itself. |
| 34 | 15:05 | [34-15-05-about-window-on-gpu-free-boot.png](34-15-05-about-window-on-gpu-free-boot.png) | **The "About This Mac" window working** — booted from the GPU-free USB stick, with the NullMoth driver inactive. Mac Pro (2019), Ryzen 5 1600, 8 GB DDR4, serial `F5KPZPY3P7QM`, macOS 15.8.3, "Display 5 MB". This is the A/B evidence that the crash needs the **active** NVIDIA driver: the same window is what crashes on the internal SSD. |

> The photographs are JPEGs (that is what the phone produced); they are stored
> with the `.jpg` extension so that GitHub serves them with the correct
> content type.
