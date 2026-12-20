# 06 — Tools reference

Everything in `06-tools/` that matters for reproducing or repairing this
machine. Two families: the **Lenovo/Windows** side (`*.ps1`, `*.py`,
`*.bat`) and the **macOS** side (`mcode-*.sh`).

> **File hygiene (both sides).** All scripts are **UTF-8 without BOM** and
> **LF line endings**. A BOM makes bash choke on line 1; CRLF breaks `sed`
> and Apple's tooling. `.gitattributes` pins `* text=auto eol=lf`.
>
> **Never run `python3` on the Mac** — it is only the Xcode Command Line
> Tools stub and triggers a multi-gigabyte download. Python is fine on the
> Lenovo; on the Mac use `plutil` and `PlistBuddy`.

---

## The verification and diagnostic tools (start here)

### `verify-all.py` — the offline check of the whole project

```powershell
python 06-tools/verify-all.py          # on the Lenovo, with the stick plugged in
```

86 assertions across the stick's two OpenCore configs (no GPU boot-args,
`-v` kept, `nullmoth-remove` **not** in the `Delete` list, `csr` untouched,
`ScanPolicy 0`, vendor kexts present, native kext absent), the baseline
copies (byte-identical to the live stick), the cached internal-SSD config
(GPU boot-args, `csr 0x0A43`, the `Delete` list, `HideAuxiliary true`,
`ScanPolicy 0`, the custom entry, `SSDT-HPET` disabled, the IONDRVSupport
block) and the repository itself. Last run: **86 passed, 0 failed**.

### `verify-clone.py` — check that a fresh clone renders and works

```powershell
git clone https://github.com/PawanKumar-Dev/hackintosh-amd.git
python 06-tools/verify-clone.py
```

Checks the image formats against their extensions, every relative markdown
link and table, the screenshot index, the shell scripts (no BOM, LF endings,
`bash -n`) and the python helpers. Last run against the `v1.0.0` tag:
**0 failures, 0 warnings**.

### `verify-release.py` — check a published release

```powershell
python 06-tools/verify-release.py
```

Reads the release metadata from the GitHub API (using the credential already
in the Windows credential manager — the token is never printed), downloads
both source archives, and proves that they contain **exactly** the tracked
files of the tag, that `README.md` is byte-identical to the clone, and that
the tagged tree still passes `verify-clone.py`. Run against `v1.0.0`:
release published and final, both archives complete (every tracked file of
the tag — it was rewritten during the credential purge and then moved to the
clean tip, so neither the two credential files nor the `_work/` scratch are in
it), 0 failures.


### `10-thinkpad-x1-carbon/` — the second machine

The same kit, built for an **Intel Tiger Lake** laptop (an X1 Carbon Gen 9:
i5-1145G7, Iris Xe `8086:9A49`, AX201, ALC287, ELAN touchpad):

| Tool | What it does |
|---|---|
| `build-efi.py` | builds the whole EFI — OpenCore 1.0.8, 24 kexts, 7 SSDTs, `MacBookPro16,2` — and runs **ocvalidate** on it. The configuration is derived from the Ryzen PC's working NullMoth config, with every AMD/NVIDIA setting replaced by the Intel truth |
| `map-usb.py` | builds `UTBMap.kext` for **this** machine, non-interactively: it drives the patched USBToolBox mapper with its menus, its WMI layer and its import-time side effects all bypassed (60 seconds instead of many minutes) |
| `stage-kexts.py` | extracts the downloaded kext archives into a staging folder |
| `verify-backup.py` | the three-gate verification of the Ryzen PC's stick backup (manifest, no orphans, byte-for-byte against the original) |
| `config-template.plist` | the ThinkPad configuration with **placeholder serials** — the real ones live only in the local `90-local-kit\thinkpad-efi` |
| `PLAN.md`, `README.md`, `BACKUP-VERIFICATION.txt` | the plan, the write-up and the proof that the backup is sound |

### `verify-consistency.py` — check that the docs agree with the repository

```powershell
python 06-tools/verify-consistency.py
```

A documentation bug is invisible until someone follows it. This verifier
compares **every markdown file** against the ground truth:

* every screenshot, pitfall, patch and kit-file count quoted anywhere in the
  docs matches the reality (`docs/screenshots/README.md`, the §3d list,
  `patches-master.plist`, `SHA256SUMS.txt`);
* every `csr` value claimed is one the machine really uses — `0x0A43` on the
  internal SSD, `0x0A77` on the stick, or the `0x0077` union term;
* both live `boot-args` strings are quoted **verbatim** in the build guide;
* `AGENTS.md` still carries the rules the live configs depend on (the
  driver-off flag, the `NVRAM → Delete` list, the GPU-free fallback, the app
  that rewrites every OpenCore);
* the **published release body** agrees with the repository.

Two statements are deliberately exempt because they are history, not claims:
*"23/23 files verified"* (what the Ryzen PC had at the time) and *"27
patches"* (the set before the two extras were removed).

Last run: **0 failures**.

### `verify-guide.py` — check that the build guide still covers every pitfall

```powershell
python 06-tools/verify-guide.py
```

The build guide (`START-HERE.md`) is the one document a new person follows, so
it is the one that rots. This verifier is the guard:

* every pitfall from the project's history (the whole **§3d** list) is still
  present, each with its key markers — the `nullmoth-remove` rule, the
  GPU-free fallback, the vendor Wi-Fi layout, the `NSKeyedArchiver` store, the
  ESP fsck, and so on;
* every kit file the guide names still exists on disk — so a renamed or
  deleted tool cannot leave a dead instruction behind (it is how the
  `MountEFI.bat` reference was caught);
* the numbers in the guide are the numbers the repository has: the
  `SHA256SUMS.txt` file count, the patch count in `patches-master.plist`, the
  `boot-args` tokens of **both** live configs, and both `csr-active-config`
  values;
* the guide still keeps `-v`, `keepsyms=1`, `nvrmsettle=10000` and `alcid=`.

Last run: **0 failures**.

### `check-configs.py` — cross-check the four live configs in the repo

```powershell
python 06-tools/check-configs.py
```

Reads `09-final-configs/*.plist` and asserts the things that must differ
between the two ESPs and the things that must not: the internal SSD keeps the
GPU boot-args, `csr 0x0A43`, `nullmoth-remove` in `NVRAM → Delete` and
`HideAuxiliary true`; the stick stays GPU-free (`nv_disable=1 -nvoff`, no
`nvfb=1`), keeps `csr 0x0A77`, does **not** delete `nullmoth-remove` and keeps
its full picker; both carry the same **25** patches, `ScanPolicy 0` and the
custom picker entry, and each ESP's `EFI/OC` and `EFI/BOOT` copies agree.
Last run: **0 failures**.

### `deep-verify-mac.sh` — fingerprint the internal SSD's ESP (needs root)

```bash
# on the Mac, in its own Terminal
sudo sh /Users/pk/mcode-kit/deep-verify.sh
```

Mounts `/dev/disk0s1`, prints the SHA-256 of **both live** `config.plist`
files, shows their boot-args / `csr` / picker entries, copies the newest
`opencore-*.txt` boot log to `~/mcode-kit/`, then unmounts and runs
`fsck_msdos -y` so the next boot writes a fresh log. The report is written to
`/Users/pk/mcode-kit/deep-verify.out` — **readable over SSH without root**, so
the Lenovo can fetch it and compare the hashes against
`09-final-configs/internal-*.plist`.

### `mcode-native-wifi-diag.sh` / `mcode-remote-diag.sh` — on the Mac

Read-only. They report the loaded kexts, the USB bus, the driver's own log
and the network services. `mcode-remote-diag.sh` additionally uploads the
report to `https://paste.rs` and prints the URL, which is how a report gets
out of a machine with no internet.

### `mcode-up.sh` — the one-command runner

```bash
bash /Volumes/MACOS-SETUP/mcode-up.sh
```

On the Mac: collects the diagnosis, saves it **on the stick**
(`mcode-diag-<timestamp>.txt`), uploads it if there is internet, mounts the
internal SSD's ESP (it discovers the EFI partition itself — `diskutil info`
reports the volume name as `EFI`, *not* the string `EFI (FAT)`), copies the
newest `opencore-*.txt` log, and restarts the Wi-Fi daemon.

---

## The Wi-Fi stack

### `mcode-install-wlan.sh` — install the vendor stack correctly

```bash
sudo bash /Library/Application\ Support/WLAN/../../../Volumes/MACOS-SETUP/mcode-install-wlan.sh
```

Creates `/Library/Application Support/WLAN/` with the app, the helper
(setuid root), the `Wlan.SoftwareDaemon` LaunchDaemon and the `WlanAC`
LaunchAgent, then loads both. This is the script that fixed "it forgets
every reboot".

### `mcode-revert-wifi.sh` — put the vendor driver back on the internal SSD

Restores the `config.plist.bak-nativewifi-*` backups from the internal SSD's
ESP (they carry the GPU configuration unchanged), verifies boot-args, `csr`,
the `Delete` list, `HideAuxiliary`, `ScanPolicy` and the kext list, and
prints them.

### `mcode-wifi-daemon.sh` — the old watchdog (parked)

Kept for the record. It ran `wpa_supplicant` with a saved profile and
requested DHCP. It **cannot associate** with the Realtek driver (the `osx`
shim never receives scan results), which is why it is now parked as
`com.mcode.wifi.plist.disabled-*`. Its interface detection was also fixed
along the way: it used to look for the adapter under `/sys/class/net` (a
Linux path) and to match the hardware port by field number, so on macOS it
found nothing at all.

### `mcode-fix-wifi-profile.sh` — rebuild the wpa profile from the stick's credentials

Tries the profile twice (2.4 GHz pinned, then unpinned), restarts the
supplicant and reports which one worked. The password is never printed.

### `mcode-native-wifi-reload.sh` — reload the native Airport driver

`kmutil unload -b <bundle-id>` then `kmutil load -b <bundle-id>`. Note
**macOS 15 has no `kmutil uninstall`** — the subcommand is `unload`, and
`kmutil rebuild` rebuilds the auxiliary collection.

---

## The Windows / Lenovo side

| Script | What it does |
|---|---|
| `macssh.ps1` | runs a local `.sh` on the Mac over SSH (base64 transport — piping raw bytes made PowerShell prepend a UTF-8 BOM and bash choked on line 1) |
| `restore-stick-safe.ps1` | restores the stick's OpenCore from the baseline copies |
| `preflight.ps1` / `preflight.bat` | checks the Lenovo's own environment before a build session |
| `finish-efi.py` / `finish-efi.bat` | writes the final EFI onto the ESPs |
| `build-ryzen-bundle.py` | assembles the OpenCore + kext bundle for this CPU |
| `amd-quirk-fix.ps1` | corrects the AMD-specific quirks in a config |
| `patch-oc-phase2.py` | the second-phase config patch |
| `harden-stick.ps1` / `final-stick-pass.ps1` / `final-pass.ps1` | the stick's hardening passes (this is what keeps it GPU-free) |
| `fix-stick-boot.ps1`, `revert-to-dormant.ps1`, `park-driver.ps1`, `restore-delete.ps1` | recovery paths back to the known-good state |
| `add-hpet.py` | builds the `SSDT-HPET.aml` that Darwin 21 recovery needs (still missing — see [01](01-hardware-and-build.md)) |
| `deploy_menu.py`, `seed-app-cache.bat` | the installer menu and the app cache seeding |
| `test_finish_efi.py`, `test_menu.sh` | the test harnesses for the two scripts above |

## The macOS side

| Script | What it does |
|---|---|
| `mcode-mount-internal.sh` | `fsck_msdos` + `mount_msdos` for the internal SSD's ESP, and makes it editable without root (`chmod -R a+rwX`) |
| `mcode-install-native-wifi.sh` | the (now reverted) installation of the native Airport kext — kept because the README of that project is the reason the vendor stack was needed |

---

## Reaching the Mac from the Lenovo

```powershell
# run a shell script on the Mac
powershell -NoProfile -ExecutionPolicy Bypass -File "C:\Projects\hackintosh-amd\06-tools\macssh.ps1" -Script "<local>.sh"

# copy a file
scp -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes "<local>" pk@10.103.143.113:/Users/pk/<name>

# quick state probe
ssh -i "C:\Users\Pk\AppData\Local\Temp\mcode_mac" -o BatchMode=yes pk@10.103.143.113 "sysctl -n kern.bootargs; kmutil showloaded --list-only | grep -i nullmoth"
```

**When the Mac has no network** (the Wi-Fi is down), use the paste relay
(`mcode-remote-diag.sh`) or the USB stick's data partition — and remember
that `sudo` over a non-interactive SSH session needs a password, which is
why a temporary `NOPASSWD` rule is sometimes the only way through. It was
used in this project and **removed again at the end**.
