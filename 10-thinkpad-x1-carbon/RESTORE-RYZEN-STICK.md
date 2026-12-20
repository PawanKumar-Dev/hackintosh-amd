# Restoring the Ryzen PC's USB stick

This folder is the backup of the **Ryzen PC's USB stick** — the TOSHIBA
MQ01ABD100 that carries that machine's OpenCore EFI and the offline macOS
installer. It was taken on 2026-12-06 and every file was verified byte for
byte against the original.

## What is in here

| Folder / file | What it is |
|---|---|
| `MACOSOC-EFI\` | the stick's 2 GB FAT32 partition: the whole OpenCore EFI of the Ryzen machine (`EFI\OC\config.plist`, the Kexts, the ACPI tables, the drivers and the two "1401: Remove NVIDIA driver" tools) |
| `MACOS-SETUP\` | the stick's 929 GB exFAT partition: the offline macOS payload (`InstallAssistant.pkg`, 14.9 GB), the NullMoth driver package, the 1401 macOS app, the vendor StatusBarApp, `kit\`, `safe-baseline\`, `UnPlugged.command` and the `mcode-*.sh` tools |
| `repo-critical\` | the authoritative copies from the repository: `09-final-configs\`, `patches-master.plist`, `docs\evidence\`, `SHA256SUMS.txt`, `HANDOVER.md`, `AGENTS.md`, `restore-stick-safe.ps1`, and the `safe-baseline\` configs |
| `BACKUP-MANIFEST.txt` | the SHA-256 of every file above, in the form `<sha256>  <area>\<path>` |
| `backup-progress.log` | the log of the backup run itself |

## The two ways to use it

### A. The stick is intact, only its configuration drifted

Do **not** reformat anything. Copy the two config files back over the live
ones and re-verify:

* Windows (Lenovo): `06-tools\restore-stick-safe.ps1`
* macOS (the Ryzen PC): `/Volumes/MACOS-SETUP/safe-baseline/restore-stick-safe.sh`

Both restore from the `safe-baseline\` copies, which are in `repo-critical\` here
and in the repository.

### B. The stick has to be rebuilt from scratch

**On Windows (Lenovo), with the stick plugged in:**

1. Delete both partitions on the stick and create:
   * one **2 GB FAT32** partition (this becomes `MACOSOC`, the OpenCore EFI), and
   * one **exFAT** partition of whatever size is left (this becomes `MACOS-SETUP`).
2. Copy the **contents** of `MACOSOC-EFI\` into the root of the FAT32 partition
   — so the stick ends up with `EFI\OC\config.plist` and friends.
3. Copy the **contents** of `MACOS-SETUP\` into the exFAT partition.
4. Verify every file against `BACKUP-MANIFEST.txt` (`verify-backup.py`, or any
   SHA-256 tool: the manifest is in `sha256sum -c` format).

**On macOS (the Ryzen PC), with the stick plugged in:** `diskutil list`
to find the device (usually `/dev/disk2`), then `diskutil eraseDisk` with
`MS-DOS FAT32` for the EFI partition and `ExFAT` for the other, or let
`restore-stick-safe.sh` do the copy.

**What must be true afterwards** (this is the known-good state):

```
D: MACOSOC      (FAT32, 2 GB)   boot-args: -v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff
                                csr: 0x0A77
                                NVRAM → Delete: boot-args, ForceDisplayRotationInEFI, csr-active-config
                                                 (NO nullmoth-remove - the removal tools need it absent)
E: MACOS-SETUP  (exFAT)         the offline payload and the tools
```

**Rule 1 of the project: the fallback stick stays GPU-free.** No `nvfb=1`, no
`nvaccel=1`, no `nvrmsettle`, no `csr` change beyond `0x0A77`. The 1401 app
rewrites `boot-args` in every OpenCore it can reach, so after any macOS launch
that touched the stick, check that the boot-args are still the dormant string
above and restore them if they are not.

## Verify the backup any time

```
python verify-backup.py
```

It re-hashes every file in the backup against `BACKUP-MANIFEST.txt`, checks
that nothing is missing from the manifest, and — while the original stick is
still attached — compares every file with the original again.
