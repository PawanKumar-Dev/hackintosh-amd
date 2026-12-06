# Evidence — the boot that proved it

`boot-log-2026-12-06-070239.txt` is OpenCore's own log from the
**2026-12-06 12:32 IST (07:02 UTC)** cold reboot — the boot in which the
machine **reconnected to the Wi-Fi by itself**, with no password typed and
nobody logged in, while the GPU came up at 4 GB / Metal 3.

SHA-256 `7bdab9eda0d83413571303fd0234a7ab69da82a6ebff4193b537450022ae9269`,
262 144 bytes, copied straight off the ESP.

## The lines that matter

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

Together they prove, from the bootloader's own mouth, that:

* the **internal SSD's** OpenCore booted (not the stick's GPU-free copy);
* the configuration was the internal SSD's own `config.plist` — the log
  reports **49400 bytes**, which is the size that file had at that moment;
  the copy in `09-final-configs/internal-BOOT.plist` is **47697 bytes** today
  because the two extra AMD patches were removed from all four configs
  afterwards (1703 bytes exactly — the patch cleanup at 14:44 IST);
* the GPU boot-args reached the kernel, including `nvrmsettle=10000`;
* `nullmoth-remove` was deleted (or absent) at boot, so the NVIDIA driver
  stayed **on**;
* the **vendor** Realtek driver was injected — the native Airport kext was
  not.

The matching machine-side state at the same moment:

```
Chipset Model : NVIDIA GeForce GTX 1650
VRAM (Total)  : 4 GB
Metal Support : Metal 3
en1           : inet 10.103.143.113   status: active
```

and `sudo diskutil unmount /dev/disk0s1` + `sudo fsck_msdos -y /dev/disk0s1`
were run afterwards, so the ESP's FAT is clean and the **next** boot will
write a log here too.
