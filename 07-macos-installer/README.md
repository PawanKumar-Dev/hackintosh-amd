# macOS 15.8 Sequoia — recovery installer

Self-contained documentation for the contents of this folder.

| File | Bytes | SHA256 (first 16) | Role |
|---|---|---|---|
| `com.apple.recovery.boot/BaseSystem.dmg` | 884,317,790 | `7314eb401f5e8408…` | The bootable macOS recovery image |
| `com.apple.recovery.boot/BaseSystem.chunklist` | 3,352 | — | Apple's binary (`CNKL`) chunk manifest for the image |

**Version:** macOS **15.8** (Sequoia) · **Architecture:** x86_64 · **Downloaded:** 2026-11-05

---

## 1. What this actually is

This is a **recovery installer**, not a full offline installer. It contains enough of macOS to
boot into the Installer environment and start the setup assistant, then it **downloads the
remaining ~10 GB from Apple** during the installation itself.

| | Recovery installer (this) | Full offline installer |
|---|---|---|
| Size | **844 MB** | ~13 GB |
| Needs network at install time | **Yes** | No |
| Created from Windows | Yes (`macrecovery`) | Awkward |
| Normal method for OpenCore | **Yes** | No |

That size difference is expected and not a truncated download. If the ~844 MB figure looks
wrong to you, compare against the byte count above — an interrupted download would land
short of 884,317,790 bytes.

**Planning consequence:** the target PC must have **working Ethernet** before you start the
installer. Your board's RTL8111H is covered by `RealtekRTL8111.kext` in `../02-kexts/ready/`.
It also must have **working USB input**, since you'll be clicking through the installer — see
the USB port mapping step in `../START-HERE.md` §3.2. Both are reasons not to skip ahead.

---

## 2. Provenance — exactly how this file was obtained

Downloaded from Apple's own servers using `macrecovery` from **OpenCore 1.0.8**, which is in
`../01-bootloader/OpenCore-1.0.8-RELEASE/Utilities/macrecovery/`.

```bat
python macrecovery.py -b Mac-7BA5B2D9E42DDD94 -m 00000000000000000 -o <outdir> download
```

| Field | Value |
|---|---|
| Board ID | `Mac-7BA5B2D9E42DDD94` |
| That board ID is | **iMacPro1,1** |
| Apple product | `696-28424` (recovery image `082-33203`) |
| Source | `oscdn.apple.com/content/downloads/04/11/082-33203/…/RecoveryImage/` |
| MLB supplied | `00000000000000000` (dummy — only used to build the request, not to authenticate) |

The board ID determines **which macOS version Apple serves**. `Mac-7BA5B2D9E42DDD94`
(iMacPro1,1) is served **15.8**, which is the last Sequoia release for that model and the
branch the NullMoth NVIDIA driver was tested against.

Nothing here is modified, patched, or repackaged — it is an unaltered Apple image. All
Hackintosh changes live in the EFI folder, never in the installer.

---

## 3. Integrity

**Verified at download time.** `macrecovery` checks the image chunk-by-chunk against
`BaseSystem.chunklist` as part of the download step. This run passed all 85 chunks of 10 MiB
and reported `Image verification complete!` with exit code 0. Because the chunklist is
Apple's own manifest, that is stronger evidence of authenticity than any hash this kit could
generate.

**Recorded hash** (also in `../SHA256SUMS.txt`):

```
7314eb401f5e84087f621b3599f0ad21ca3cdcc2685ea2da7f76806792328e20  BaseSystem.dmg
```

**To re-verify later** (checks for disk corruption or tampering):

```bat
:: Windows
certutil -hashfile com.apple.recovery.boot\BaseSystem.dmg SHA256
```
```bash
# Git Bash / WSL
cd com.apple.recovery.boot && sha256sum BaseSystem.dmg
```

> ⚠️ **Don't reach for `macrecovery.py verify` for this.** Despite the name, that action
> validates an **MLB serial number** against Apple's service — it does not verify the image.
> There is no standalone image-re-verify action in the tool; the chunklist check only runs
> during `download`. Use the hash above for later checks.

The `.chunklist` is a binary format starting with the magic `CNKL`, not an XML plist. That's
correct — don't try to open it as text.

---

## 4. How to use it

Format a USB stick (8 GB is plenty; 1 GB is the floor) as **FAT32** and lay it out like this:

```
[USB root]
├── EFI\                        <- from ../01-bootloader/OpenCore-1.0.8-RELEASE/X64/EFI
│   ├── BOOT\BOOTx64.efi
│   └── OC\                     <- your config.plist, Kexts, ACPI, Drivers
└── com.apple.recovery.boot\    <- copy this whole folder, name must be exact
    ├── BaseSystem.dmg
    └── BaseSystem.chunklist
```

The folder name **must** stay `com.apple.recovery.boot` — that's the path OpenCore looks for
(it's also `macrecovery`'s default output directory, which is why it's named that way). At the
OpenCore picker you'll then see an entry like *"macOS Base System"*.

Both files must be present. A `BaseSystem.dmg` without its `.chunklist` will not be offered.

---

## 5. What happens during installation

1. Boot the stick, pick *macOS Base System*.
2. The recovery environment loads. If your USB map isn't right, **your keyboard and mouse die here** —
   this is the exact failure mode from your earlier attempt.
3. Open **Disk Utility**, erase the target disk as **APFS** with a **GUID** partition map.
4. Run **Install macOS**. It now pulls the remaining ~10 GB from Apple.
5. It reboots several times. **Keep the USB plugged in** and keep booting from it until the
   install finishes and you've copied your EFI to the internal disk's EFI partition.

**Target disk space:** budget **40 GB minimum**, 60 GB+ realistic. Your 8 GB of RAM is fine here;
the installer is disk-hungry, not RAM-hungry.

---

## 6. Getting a different version

Change the board ID. These come from the tool's own `boards.json` (77 entries):

| Board ID | Model | Apple serves |
|---|---|---|
| `Mac-7BA5B2D9E42DDD94` | iMacPro1,1 | **15.8** ← what you have |
| `Mac-AA95B1DDAB278B95` | iMac19,1 | 15.8 |
| `Mac-1E7E29AD0135F9BC` | iMac19,2 | 15.8 |
| `Mac-27AD2F918AE68F61` | MacPro7,1 | **26.7 (Tahoe)** |

```bat
:: from ..\01-bootloader\OpenCore-1.0.8-RELEASE\Utilities\macrecovery
python macrecovery.py -b Mac-27AD2F918AE68F61 -m 00000000000000000 -o <outdir> download
```

> ⚠️ **Your SMBIOS must match the macOS version.** Sequoia with a dGPU → `iMacPro1,1` (what this
> kit assumes, and what the NVIDIA driver was tested on). Tahoe → `MacPro7,1`, because iMacPro1,1
> is *not* a Tahoe-supported model. A Tahoe install with iMacPro1,1 in `config.plist` is a
> supported-configuration error that produces confusing failures, not a clear error message.

Also **add `-os latest`** if you want Apple's newest build for that board rather than the default.

---

## 7. Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| No *macOS Base System* entry in the picker | `.chunklist` missing, or folder renamed | Restore exact `com.apple.recovery.boot` name, both files inside |
| Entry appears, hangs at Apple logo | EFI problem, **not** the image | Check AMD patches, core-count `06`, `ProvideCurrentCpuInfo` |
| Keyboard/mouse die after logo | USB ports unmapped | Do `../04-usb` mapping **before** booting again |
| Installer says no network / can't reach Apple | Ethernet kext not loading | Verify `RealtekRTL8111.kext` is in `Kernel → Add` |
| Download dies mid-install | Network dropped during the ~10 GB stage | Re-run Install macOS; it resumes from the recovery environment |
| Suspect a corrupt image | Bad download | Re-check the SHA256 above; if it differs, re-download |

If in doubt, **re-download rather than repair** — it's 844 MB and the chunklist check will tell
you immediately whether you got a good copy.

---

## 8. Related

- **`../START-HERE.md`** — the full build order for this Ryzen 5 1600 / A320M-K / GTX 1650 system
- **`../SHA256SUMS.txt`** — hashes for all 20 archives in the kit
- **`../06-tools/gibMacOS-master/`** — alternative downloader, if `macrecovery` ever fails
- **`../05-gpu-nvidia/1401-Windows-2.7.2.zip`** — can build the whole USB (macOS + EFI) itself,
  bypassing this folder entirely

## 9. Licensing

macOS is licensed for Apple-branded hardware only. Running it on a PC is a well-known,
unimplemented constraint, but it is the actual legal position, and this documentation doesn't
change it. The image itself is unmodified Apple software — nothing here circumvents licensing
or copy protection.
