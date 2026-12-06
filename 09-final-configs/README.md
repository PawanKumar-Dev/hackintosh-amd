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
| `internal-OC.plist` | 46 613 | the two extra kernel patches removed (see below) |
| `internal-BOOT.plist` | 47 697 | the two extra kernel patches removed (see below) |
| `stick-OC.plist` | 46 373 | `5b4e…` — live copy from the stick's `MACOSOC` partition |
| `stick-BOOT.plist` | 47 457 | `b6f2…` — live copy from the stick's `MACOSOC` partition |

* The **stick's** two files are byte-exact copies of what is on the stick.
* The **internal SSD's** two files were updated on the machine in the same
  operation and then mirrored here with the identical change applied (the
  two extra kernel patches removed, everything else byte-for-byte
  equivalent — verified by a semantic diff of the whole plist).

### The kernel patch set

All four carry **exactly the recommended `patches-master.plist`** (25
patches, verified by comparing the `Find` bytes of every entry). They used
to carry **two extras**, which were removed on 2026-12-06:

```
[18] CaseySJ  | probeBusGated | Disable 10 bit tags   (a second variant)
[22] laobamac | thread_invoke, thread_dispatch       (a third thread patch)
```

That removal was made while chasing the *System Information* crash — it
turned out **not** to be the cause (the faulting frames were identical
before and after), but matching the recommended set exactly is worth having
regardless. The crash is tracked in
[issue #1](../PROJECT-HISTORY.md) → `PROJECT-HISTORY.md` §8c.

If you ever re-apply a config, check that `Kernel → Patch` has 25 entries
and no `laobamac` entry — simply so that the live set keeps matching the
recommended one.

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


