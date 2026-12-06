# 09 — The final OpenCore configurations

These are the **live** `config.plist` files, read straight off the two ESPs
and checksum-verified, so that the repository contains the configuration that
actually runs — not a reconstruction of it.

| File | Lives on | What it is |
|---|---|---|
| `internal-OC.plist` | internal SSD → `EFI/OC/config.plist` | the machine's configuration: **GPU on**, vendor Wi-Fi driver |
| `internal-BOOT.plist` | internal SSD → `EFI/BOOT/config.plist` | the same for the fallback booter path (`\EFI\BOOT\BOOTX64.EFI`) |
| `stick-OC.plist` | USB stick → `EFI/OC/config.plist` | the **GPU-free fallback** copy |
| `stick-BOOT.plist` | USB stick → `EFI/BOOT/config.plist` | the stick's fallback booter path — **this is the one the stick actually boots** (it boots through `\EFI\BOOT\BOOTX64.EFI`) |

## What the two differ in

| | internal SSD | USB stick |
|---|---|---|
| `boot-args` | `-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 nvrmsettle=10000` | `-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff` |
| `csr-active-config` | `0x0A43` | `0x0A77` |
| `NVRAM → Delete` | `boot-args`, `ForceDisplayRotationInEFI`, `csr-active-config`, **`nullmoth-remove`** | the same **without** `nullmoth-remove`, so the stick's "Remove NVIDIA driver" tools keep working |
| `HideAuxiliary` | `true` (compact picker) | `false` (full picker) |
| `ScanPolicy` | `0` | `0` |
| Wi-Fi kexts | `RtWlanU`, `RtWlanU1827` | `RtWlanU`, `RtWlanU1827` |

## How to use them

```bash
# 1. mount the ESP you want to change
sudo fsck_msdos -y /dev/disk0s1          # internal SSD
sudo mkdir -p /private/tmp/efi
sudo mount_msdos /dev/disk0s1 /private/tmp/efi

# 2. copy the matching file over it
sudo cp internal-OC.plist /private/tmp/efi/EFI/OC/config.plist
sudo cp internal-BOOT.plist /private/tmp/efi/EFI/BOOT/config.plist

# 3. unmount cleanly, so OpenCore can write its log on the next boot
sudo diskutil unmount /dev/disk0s1
```

For the stick, use the same steps with the stick's own device node and
`stick-OC.plist` / `stick-BOOT.plist`.

> **Always change both copies.** The internal SSD boots through
> `\EFI\BOOT\BOOTX64.EFI` → `EFI/BOOT/config.plist`; the stick does the same.
> `EFI/OC/config.plist` is what `OpenCore.efi` reads when it is started
> directly.

## A note on the older copy in the repository

`_preserve/esp-backup/EFI/OC/config.plist` is an **earlier** snapshot, kept
because it is part of the preserved ESP. Its boot-args still say `alcid=13`,
have no `npci=0x2000` and no `nvrmsettle=10000` — it is **not** the
configuration that is running. Use the files in this folder.

## Provenance

All four files were fetched from the live machine and verified against the
SHA-256 it computed for each one:

| File | bytes | sha256 |
|---|---|---|
| `internal-OC.plist` | 48 316 | `ef1036d154daa6d852e28c35bd8c49cadf409d0a4525cf741fe028ec30ab0764` |
| `internal-BOOT.plist` | 49 400 | `d8d83b2d330e2dfd043b3aa72b49e17875114859e04437bc5a796c3f1a1af5cf` |
| `stick-OC.plist` | 48 076 | `7636d8645bddfd50…` |
| `stick-BOOT.plist` | 49 160 | `d55bc0f2065cd355…` |

* The internal SSD's files were read off its mounted ESP
  (`/private/tmp/efi/EFI/…`) — that is the configuration that booted the
  machine on 2026-12-06 with the GPU at 4 GB / Metal 3 and the dongle
  connected by itself.
* The stick's files were read off the stick's own `MACOSOC` partition.
* `06-tools/verify-all.py` re-checks the essential invariants of the stick's
  copy (no GPU boot-args, `-v` kept, `nullmoth-remove` absent from the
  `Delete` list, `csr` untouched, `ScanPolicy 0`, vendor kexts injected, the
  native kext absent).
* The stick's two files are identical to the baseline copies in
  `_work/safe-baseline/` — the fallback has not drifted from its baseline.

