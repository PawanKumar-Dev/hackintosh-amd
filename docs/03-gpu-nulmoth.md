# 03 — The GPU: NullMoth on a GTX 1650

The GTX 1650 is not supported by any released NVIDIA macOS driver, and the
unofficial "path A" driver (the one the 1401 app installs) is not an Apple
NVDA driver at all. **NullMoth** is: a from-scratch NVIDIA driver for modern
macOS, MIT-licensed for research and **PolyForm Noncommercial** for
everything else.

This is the story of getting it to drive the display, in the order it
happened, because every step was a dead end that cost real time.

## The goal

```
Chipset Model : NVIDIA GeForce GTX 1650
VRAM (Total)  : 4 GB
Metal Support : Metal 3
Resolution    : 1920 x 1080 (1080p FHD)
```

## Step 1 — the 5 MB display

Out of the box the card showed up as the **basic framebuffer**: a 5 MB
display at 1280×1024, no Metal, no acceleration. That is what macOS shows for
a card it does not understand.

## Step 2 — the driver install, and the machine becoming unbootable

The first NullMoth install **froze the machine at `EXITBS:START`** and
auto-rebooted it. A GPU-armed boot that hangs is the classic failure of this
driver family. The fix is to keep the GPU **off** in the fallback OpenCore —
that is what the USB stick's copy is for (see
[02-opencore-configuration.md](02-opencore-configuration.md)).

## Step 3 — the app that keeps re-arming the arguments

The 1401 app edits **every** OpenCore it finds on the machine, on **every**
macOS launch, and puts the GPU boot-args back. Anything typed into a config
by hand is therefore provisional. Two consequences:

* the configuration must be **verified by reading it back** from the ESP;
* the `NVRAM → Delete` list must contain `boot-args`, so that the
  configuration's value wins over whatever the app wrote.

## Step 4 — driver 3.2

NullMoth 3.2 fixed the freeze. Installed as four kexts in `/Library/Extensions`
(`NVRM`, `NVAccel`, `NVRMFB`, `NVRMAGDC`) plus the GSP firmware
(620.70.06) and `nvmtl-allow.txt` (mode 644, root:wheel).

## Step 5 — all four kexts loaded, and still a 5 MB display

This was the confusing one. `kmutil showloaded` showed all four NullMoth
kexts loaded, the card was claimed, and the display was *still* the basic
framebuffer.

The root cause was a **stale NVRAM flag**:

```
7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove = 1
```

Upstream's `kexts/NVRMFB/nvrm_off.h` decides in `nvrm_driver_off()`:

* `-nvoff` in boot-args → driver off, **or**
* the `nullmoth-remove` NVRAM flag is set → driver off, **or**
* the boot guard tripped (two starts without a display) → driver off.

When the driver is off, NVRMFB only publishes the *firmware* raster:

```
NVRMFB: driver off - firmware framebuffer 1280x1024 rowbytes 5120 in BAR2 lights the screen
```

That is exactly the 5 MB display — the kexts were fine all along.

**The fix is permanent, not a one-off:**

```
nvram 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove   # 1 = driver is off
sudo nvram -d 7C436110-AB2A-4BBB-A880-FE41995C9F82:nullmoth-remove
```

and then put `nullmoth-remove` into `NVRAM → Delete` of the internal SSD's
config, so OpenCore removes the flag at every boot. The flag is set by the
picker's `1401: Remove NVIDIA driver` tools and is **not** cleared when the
driver is reinstalled.

After the flag was cleared, the boot guard also cleared
(`nullmoth-nv-starts` absent, `nullmoth-nv-ok = 1`) and the display came up
at 1920×1080 with Metal 3.

## Step 6 — the BAR1 ceiling (cosmetic, still open)

```
nvAllocVram … REFUSED — BAR1 budget spent
```

The firmware only offers a 64 MB BAR1. Enabling **Above 4G Decoding** and
**Resizable BAR** in the BIOS would lift it. Cosmetic today — it is a
performance ceiling under load, not a correctness problem.

## The boot-args that work

```
-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 nvfb=1 nvaccel=1 nvfbheads=4
-nvkmsnosmooth amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0
nvrmsettle=10000
```

| Argument | Why |
|---|---|
| `-v` | verbose boot — kept everywhere on purpose, it is the only diagnostic channel |
| `keepsyms=1` | keep the symbols in that log |
| `gfxrst=4` | the Apple's GFX reset path the NullMoth driver expects |
| `nvfb=1` | publish the framebuffer |
| `nvaccel=1` | enable the Metal/accelerator path |
| `nvfbheads=4` | head count for the display pipeline |
| `-nvkmsnosmooth` | disable smooth scrolling in the display pipeline |
| `amfi_get_out_of_my_way=0x1`, `amfi=0x80` | let the AMD kernel patches and the unsigned kexts load |
| `ipc_control_port_options=0` | IPC options the driver needs |
| `nvrmsettle=10000` | give the driver time to settle before the guard trips |

## The fallback

The USB stick's OpenCore keeps the driver **off**:

```
-v keepsyms=1 alcid=1 npci=0x2000 nv_disable=1 gfxrst=4 -nvoff
```

`nv_disable=1` hides the card from the driver entirely, `-nvoff` keeps the
driver in its "off" state if it loads anyway. The stick also keeps
`nullmoth-remove` **out** of its `Delete` list, so its removal tools still
work. It is a known-good, GPU-free copy — and it is what saved the machine
every time the GPU experiments went wrong.
