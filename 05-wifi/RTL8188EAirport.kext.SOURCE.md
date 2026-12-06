# RTL8188EAirport.kext — provenance

Native IO80211/Airport kernel extension for the Realtek RTL8188EU/EUS USB
dongle (our adapter: USB ID `0bda:8179`).

| | |
|---|---|
| Project | https://github.com/zexry619/RTL8188EAirport |
| Version | v0.9.10 (`CFBundleIdentifier` = `io.github.zekri.RTL8188EAirport`) |
| Release archive | `RTL8188EAirport.kext.zip`, SHA-256 `566f3186a9582eed0deb25ad048d7e2afb08e588f17c88389b7466142fab6428` |
| Kext binary SHA-256 | `c32d7a6dd2548075e616a3be6981b4aacef60f136fec0074fb6078f64691e373` |
| Licence | GPL-2.0 / ISC (OpenBSD `urtwn` + `itlwm` frontend) |

The kext ships an IOKit personality dedicated to our adapter:

```
RTL8188EUSWrapper_Realtek   idVendor 3034 (0x0BDA)   idProduct 33145 (0x8179)
```

Because it attaches to Apple's own `IO80211Family`, macOS stores the Wi-Fi
password in the keychain and auto-joins the network on every boot — no
third-party status bar app, no `wpa_supplicant` profile, no password prompt.

## Install

1. Copy `RTL8188EAirport.kext` into `EFI/OC/Kexts/` (and `EFI/BOOT/Kexts/`).
2. Add it to `Kernel → Add`:

```xml
<dict>
    <key>Arch</key><string>x86_64</string>
    <key>BundlePath</key><string>RTL8188EAirport.kext</string>
    <key>Comment</key><string>Native RTL8188EU Wi-Fi</string>
    <key>Enabled</key><true/>
    <key>ExecutablePath</key><string>Contents/MacOS/RTL8188EAirport</string>
    <key>MaxKernel</key><string></string>
    <key>MinKernel</key><string>22.0.0</string>
    <key>PlistPath</key><string>Contents/Info.plist</string>
</dict>
```

3. **`RtWlanU.kext` / `RtWlanU1827.kext` must not be loaded at the same time**
   (device access conflicts) — remove them from `Kernel → Add` and from
   `/Library/Extensions`.

The USB stick deliberately **keeps** the vendor kexts in its own EFI: it is the
fallback, so it must still have working Wi-Fi if this driver misbehaves.
