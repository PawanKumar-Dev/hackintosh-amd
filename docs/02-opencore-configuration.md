# 02 — The OpenCore configuration

Everything here is the **verified** configuration of the internal SSD
(`disk0s1`), as read back from the ESP after the final reboot on
2026-12-06. Both `EFI/BOOT/config.plist` and `EFI/OC/config.plist` hold the
same values.

> The actual files are in the repository: **[09-final-configs/](../09-final-configs/)** —
> the live configs of both ESPs, read back from the machine and
> checksum-verified, plus how to copy them onto an ESP.

## NVRAM

```
7C436110-AB2A-4BBB-A880-FE41995C9F82 (Apple boot variables)
  Add    boot-args           -v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1
                              nvfbheads=4 -nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80
                              ipc_control_port_options=0 nvrmsettle=10000
          csr-active-config  0x0A43
  Delete boot-args, ForceDisplayRotationInEFI, csr-active-config, nullmoth-remove
```

* **`-v` is never removed.** Verbose boot is the only way to read a failure
  off the screen; it is kept on both ESPs deliberately.
* **`csr-active-config = 0x0A43`** — SIP relaxed enough for the third-party
  kexts, not wide open.
* **The `Delete` list is the important part.** OpenCore deletes those
  variables *before* it applies `Add`, so:
  * `nullmoth-remove` cannot survive a boot — that stale flag is what kept
    the GPU on the basic framebuffer for hours (see
    [03-gpu-nulmoth.md](03-gpu-nulmoth.md));
  * `boot-args` and `csr-active-config` are re-written from `Add` on every
    boot, which is what lets the configuration win over the 1401 app.
* **The USB stick's `Delete` list is the same *minus* `nullmoth-remove`** —
  that flag has to stay settable there, or the stick's "Remove NVIDIA driver"
  tools stop working.

## Kernel

```
Add    Lilu, WhateverGreen, VirtualSMC, AppleALC, AMFIPass, USBToolBox,
       UTBMap, RtWlanU, RtWlanU1827, AppleMCEReporterDisabler, CtlnaAHCIPort,
       RealtekRTL8111, RestrictEvents, SMCSuperIO
Block  com.apple.iokit.IONDRVSupport  (strategy: Exclude)
```

* **`RtWlanU` + `RtWlanU1827`** are the Realtek vendor driver (the Wi-Fi
  story is in [04-wifi-realtek.md](04-wifi-realtek.md)). They must never be
  loaded together with the native `RTL8188EAirport.kext` — two IO80211
  providers on one adapter means device-access conflicts.
* **`IONDRVSupport` / Exclude** is a **no-op on macOS 15.8.3**: that kext
  lives in the sealed `SystemKernelExtensions.kc`, not in the BootKC, so
  OpenCore logs `Prelinked blocker (Exclude) … Unsupported`. It is harmless.
  With the NullMoth driver on, the driver's own IOFramebuffer claim already
  blocks `IONDRVFramebuffer`.
* **`UTBMap`** is the USB port map; `USBToolBox` provides the injector. The
  map lives in the kext itself (`04-usb/`).

## Misc

```
Boot → HideAuxiliary      true      (compact picker; Spacebar shows everything)
Security → ScanPolicy     0         (scan everything)
Boot → Entries            "macOS 15 (internal SSD"  (backslash device path)
ACPI → SSDT-HPET.aml      disabled
```

### Two picker mistakes worth learning from

**`ScanPolicy = 3` empties the picker.** With the lock bits set and no
allow-list, OpenCore scans nothing, *and* a custom entry still needs its
partition handle — so both the auto-scanned macOS entry and the custom one
vanish and only the tools are left. **`ScanPolicy = 0` is correct.**
`HideAuxiliary` is what actually hides the recovery entries.

**Custom entries need backslash device paths.** The working entry is

```
PciRoot(0x0)/Pci(0x1,0x3)/Pci(0x0,0x1)/S…
```

Forward slashes produce an entry that cannot find its partition handle
("Locate the device handle in the list of partition handles (ignore it if
missing)").

### The picker as it is now

```
Macintosh HD                    ← auto-scanned macOS 15 on the internal SSD
macOS 15 (internal SSD)         ← the custom fallback entry, same target
1401: Remove NVIDIA driver
1401: Start once without NVIDIA driver
```

Press **Spacebar** at the picker to switch to Extended Mode and see the
recovery entries as well — nothing is removed, they are only hidden.

## The 1401 app rewrites every OpenCore it finds

The NVIDIA app edits `config.plist` on **every** OpenCore installation it
finds on the machine, and it re-arms the GPU boot-args. That is why the
configuration is verified by reading it back from the ESP rather than
trusting what was written, and why the `Delete` list exists at all.

## OpenCore's own log is the ground truth

OpenCore writes `opencore-<date>.txt` to the **root of the ESP it booted
from**. It shows which config was used, which kexts were injected and what
the NVRAM looked like. Two gotchas:

* **OpenCore only writes the log when the ESP's FAT is clean.** macOS
  writing to the ESP (`.fseventsd`, the 1401 app editing `config.plist`)
  leaves it dirty and the next boot produces **no log**. Repair it with
  `sudo fsck_msdos -y /dev/disk0s1` while the ESP is unmounted.
* The log is the only way to confirm *which* of the two ESPs actually booted.

## Mounting the internal ESP

```
sudo fsck_msdos -y /dev/disk0s1
sudo mount_msdos /dev/disk0s1 /private/tmp/efi
chmod -R a+rwX /private/tmp/efi        # edit without root
```

`mount_msdos` does not accept `-o uid=`; `chmod` is the way to make the
mount editable as a normal user. `diskutil unmount /dev/disk0s1` is the clean
way to release it again — `umount` fails with "Resource busy".

## Verification commands

```bash
# what actually booted
sysctl -n kern.bootargs
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove   # must not exist
nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path

# the config on the ESP
/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:7C436110-…:boot-args" /private/tmp/efi/EFI/OC/config.plist

# what is loaded
kmutil showloaded --list-only | grep -i -e nullmoth -e rtwlan
```
