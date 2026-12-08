# Evidence — OpenCore's own logs, straight off the ESP

Two logs from the **internal SSD's** ESP (`disk0s1`), copied straight off the
FAT32 partition — no reconstruction, no editing.

| File | Boot | What it proves |
|---|---|---|
| `boot-log-2026-12-08-140721.txt` | 2026-12-08 19:37 IST (14:07 UTC) — the newest boot, **with the USB stick attached** | everything at once: the internal SSD's own OpenCore booted, loaded **the configuration in this repository**, the GPU driver stayed on, the vendor Realtek driver was injected and associated by itself |
| `boot-log-2026-12-06-093956.txt` | 2026-12-06 15:10 IST (09:39 UTC) | the same, for the boot that was running at the time of the first verification |
| `boot-log-2026-12-06-070239.txt` | 2026-12-06 12:32 IST (07:02 UTC) | the cold reboot that **reconnected to the Wi-Fi by itself**, with no password typed and nobody logged in, while the GPU came up at 4 GB / Metal 3 |

---

## 0. The newest boot — `boot-log-2026-12-08-140721.txt`

SHA-256 `785bb2725f5ca59a9f02b52dd053f7b9ef0b0c3a7a15e235ba64a8fcb16c4934`,
262 144 bytes, copied from the live ESP on 2026-12-08 at 19:56 IST.

```
00:000 00:000 OC: Booter path - \EFI\BOOT\BOOTX64.EFI          ← the internal SSD's copy booted
00:000 00:000 OC: Loaded configuration of 47697 bytes           ← = 09-final-configs/internal-BOOT.plist
00:241 00:010 OC: Deleting NVRAM 7C436110-…:nullmoth-remove - Not Found
09:306 00:005 AAPL: #[EB|MBA:NV] <"-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1
                        nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
                        ipc_control_port_options=0 nvrmsettle=10000">
11:111 00:076 OC: Prelinked injection RtWlanU.kext (Realtek RTL8188EU WiFi driver) - Success
11:181 00:024 OC: Prelinked injection RtWlanU1827.kext (Realtek RTL8188EU WiFi driver) - Success
03:462 00:005 OCB: Adding custom entry 1401: Remove NVIDIA driver (tool|B:0) -> NullMothSafe.efi
```

This is the boot of **2026-12-08 19:37 IST** — the one that came back after the
machine had been dark for a day, with the **USB stick plugged in**. It is the
clearest single piece of evidence in the project, because it shows all of it at
once:

* the internal SSD's OpenCore booted and loaded **exactly** the configuration
  in this repository (47697 bytes);
* the driver-off flag was absent, so the NVIDIA driver stayed **on**;
* the GPU boot-args, including `nvrmsettle=10000`, reached the kernel;
* the **vendor** Realtek kexts were injected — and the root helper associated
  the dongle **one minute later**, with nobody logged in;
* the **stick** was attached throughout, and its own config was never
  re-armed by the 1401 app (see §3).

---

## 1. The running boot — `boot-log-2026-12-06-093956.txt`

SHA-256 `fd8aef835446dc37ab3a10e4b2f7f0bf1387a80f2cb3b764974aac1e3f539e7b`,
262 144 bytes, copied from the live ESP on 2026-12-06 at 16:02 IST.

```
00:000 00:000 OC: Booter path - \EFI\BOOT\BOOTX64.EFI          ← the internal SSD's copy booted
00:000 00:000 OC: Loaded configuration of 47697 bytes           ← = 09-final-configs/internal-BOOT.plist
00:239 00:005 OC: Deleting NVRAM 7C436110-…:nullmoth-remove - Not Found
08:491 00:005 AAPL: #[EB|MBA:NV] <"-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1
                        nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
                        ipc_control_port_options=0 nvrmsettle=10000">
10:237 00:071 OC: Prelinked injection RtWlanU.kext (Realtek RTL8188EU WiFi driver) - Success
10:296 00:016 OC: Prelinked injection RtWlanU1827.kext (Realtek RTL8188EU WiFi driver) - Success
03:687 00:010 OCB: Adding custom entry 1401: Remove NVIDIA driver (tool|B:0) -> NullMothSafe.efi
```

Together they prove, from the bootloader's own mouth, that:

* the **internal SSD's** OpenCore booted (not the stick's GPU-free copy);
* the configuration it loaded **is** the one stored in
  `09-final-configs/internal-BOOT.plist` — the log reports **47697 bytes**,
  which is exactly that file's size, and the file on the ESP hashes to the
  same SHA-256 as the repository's copy;
* the driver-off flag was absent (`nullmoth-remove - Not Found`), so the
  NVIDIA driver stayed **on**;
* the GPU boot-args reached the kernel, including `nvrmsettle=10000`;
* the **vendor** Realtek driver was injected — the native Airport kext was
  not.

The same run hashed both live files on the ESP and compared them with the
repository (`06-tools/deep-verify-mac.sh`):

```
7b9f55b24eaa82f10859a99905a30449d527b2502f16979095d1aa5b6f843582   EFI/OC/config.plist     (46613 bytes)
333c6287b680aa0ae51abfefd84010ec4ce1d51d0d20e57eee8b01e2e1039b3d   EFI/BOOT/config.plist  (47697 bytes)
```

— **byte-identical** to `09-final-configs/internal-OC.plist` and
`internal-BOOT.plist`. The USB stick's two live configs were hashed the same
way and are byte-identical to `stick-OC.plist` / `stick-BOOT.plist`.

---

## 2. The boot that reconnected by itself — `boot-log-2026-12-06-070239.txt`

SHA-256 `7bdab9eda0d83413571303fd0234a7ab69da82a6ebff4193b537450022ae9269`,
262 144 bytes.

```
00:000 OC: Booter path - \EFI\BOOT\BOOTX64.EFI          ← the internal SSD's copy booted
00:000 OC: Loaded configuration of 49400 bytes             ← the internal SSD's own config
00:330 OC: Deleting NVRAM …:nullmoth-remove - Not Found   ← the driver-off flag was gone
83:584 AAPL: #[EB|MBA:NV] <"-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1
               nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
               ipc_control_port_options=0 nvrmsettle=10000 slide=226">
85:797 OC: Prelinked injection RtWlanU.kext (Realtek RTL8188EU WiFi driver) - Success
85:866 OC: Prelinked injection RtWlanU1827.kext (Realtek RTL8188EU WiFi driver) - Success
05:915 OCB: Adding custom entry 1401: Remove NVIDIA driver (tool|B:0) -> NullMothSafe.efi
```

This is the boot that proves the Wi-Fi result: the machine **reconnected to
the Wi-Fi by itself**, with no password typed and nobody logged in, while the
GPU kept running.

> **Why 49400 bytes and not 47697?** This log was written *before* the two
> extra AMD patches were removed from all four configs (1703 bytes exactly —
> the patch cleanup at 14:44 IST). The configuration in this repository is
> the newer, 47697-byte one; the log above is the older boot, kept as the
> evidence for the Wi-Fi auto-connect.

The matching machine-side state at the same moment:

```
Chipset Model : NVIDIA GeForce GTX 1650
VRAM (Total)  : 4 GB
Metal Support : Metal 3
en1           : inet 10.103.143.113   status: active
```

---

## Housekeeping

OpenCore only writes its boot log to the ESP root when the ESP's FAT is
**clean**. macOS writing to the ESP (`.fseventsd`, the 1401 app editing
`config.plist`) leaves it dirty, and the next boot then produces **no log**.
After any run that mounted the ESP, unmount and repair it:

```
sudo diskutil unmount /dev/disk0s1
sudo fsck_msdos -y /dev/disk0s1
```

(The stick's ESP is `/dev/disk2s1` while the stick is attached.)

---

## 3. The next day — the Wi-Fi proved itself again

The machine was **rebooted unattended on 2026-12-07 at 20:06** (the ESP had
been unmounted and fsck'd the evening before, so the FAT was clean and
OpenCore could log again). One minute later, with nobody logged in:

```
/Library/Application Support/WLAN/com.realtek.utility.wifi/ProfilesList.plist
-rw-r--r--  1 pk  staff  2286 Dec  7 20:07 ProfilesList.plist     ← rewritten by the helper
-rw-rw-r--  1 pk  staff   317 Dec  7 20:07 wifiUtility.plist      ← "Last Network" = Pro 5G
```

and the machine was already on the network:

```
en1 : inet 10.103.143.113   status: active
GPU : NVIDIA GeForce GTX 1650, 4 GB, Metal 3
```

The **root** `RtWlanHelper` (the setuid helper running as a LaunchDaemon)
re-read the archived profile and associated the dongle **by itself**, and it
did so again on a different day, from a cold boot. The `StatusBarApp` was
already running as well. No password was typed and no session was opened —
which is the whole point of this project's Wi-Fi work.

### The third proof — 2026-12-08 (and its boot log, §0)

The machine then went dark: at 20:38 it was up and reachable, and by 21:00 it
answered nothing at all — not even a ping, and a sweep of the whole subnet
found no host (the build guide's **§3d.15** explains the two possible causes;
from another machine they cannot be told apart). It came back at
**19:37:35 on 2026-12-08**, and again **one minute later**, with nobody logged
in:

```
/Library/Application Support/WLAN/com.realtek.utility.wifi/ProfilesList.plist
-rw-r--r--  1 pk  staff  2286 Dec  8 19:38 ProfilesList.plist     ← rewritten by the helper
-rw-rw-r--  1 pk  staff   317 Dec  8 19:38 wifiUtility.plist
```

with the GPU still on (`nullmoth-remove` absent, `nullmoth-nv-ok = 1`, GTX 1650
/ 4 GB / Metal 3) and the same DHCP address.

That is the **third** unattended auto-connect, on three separate boots —
**2026-12-06 12:32**, **2026-12-07 20:06**, **2026-12-08 19:37**. The root
helper re-reads the archived profile and associates the dongle every time,
without a password and without a login.

### The same boot, with the USB stick attached — Rule 1 still holds

With the stick plugged back in, its two live configs hashed **exactly** to the
repository's copies:

```
3e613e9eeb68056da02f13fced5dd01fcfc096456ef3cf90b9d3a1485a390c61   /Volumes/MACOSOC/EFI/OC/config.plist
a7983f7ae61acb39ff93649dd35a94a28046a952d63df4279b66cc0bfb28f6c2   /Volumes/MACOSOC/EFI/BOOT/config.plist
```

and the fallback was still dormant:

```
boot-args = -v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff
csr       = 0x0A77
NVRAM → Delete = boot-args, ForceDisplayRotationInEFI, csr-active-config
                      (no nullmoth-remove → the stick's removal tools still work)
```

The 1401 app had **not** re-armed the stick. Both partitions mounted cleanly
(`MACOSOC` 2.1 GB FAT32, `MACOS-SETUP` 998 GB exFAT) and the installer payload
is still on the data partition.
