import os

script = r'''#!/bin/bash
# mcode-install32.sh - phase 1: install NullMoth driver 3.2 on this Mac.
# Run as:  sudo bash /Volumes/MACOS-SETUP/mcode-install32.sh
# It does NOT touch OpenCore and does NOT reboot. GPU boot-args stay dormant.
set -u

BASE="/Volumes/MACOS-SETUP/NullMoth"
TARBALL="$BASE/nullmoth-nvidia-3.2.tar.gz"
RUNFILE="$BASE/NVIDIA-Linux-x86_64-620.70.06.run"

echo "== whoami / id =="
id
[ "$(id -u)" = "0" ] || { echo "STOP: run with sudo"; exit 2; }

echo
echo "== payloads =="
ls -l "$TARBALL" "$RUNFILE" || { echo "STOP: driver payload missing on $BASE"; exit 2; }
shasum -a 256 "$RUNFILE"

echo
echo "== extracting 3.2 to a scratch dir (nothing on the stick is deleted) =="
WORK="$(mktemp -d /tmp/nm32.XXXXXX)" || exit 2
tar -xzf "$TARBALL" -C "$WORK" || { echo "STOP: tar failed"; exit 2; }
[ -f "$WORK/pkgroot/install.sh" ] || { echo "STOP: install.sh missing from package"; exit 2; }
cat "$WORK/pkgroot/VERSION"

echo
echo "== installing (this takes a few minutes: it builds kernel collections) =="
export NULLMOTH_FW_RUN="$RUNFILE"
cd "$WORK/pkgroot" || exit 2
bash ./install.sh
rc=$?

echo
echo "== result =="
echo "driver-version : $(cat /Library/NullMoth/driver-version 2>/dev/null || echo MISSING)"
echo "extensions     :"
ls -d /Library/Extensions/*.kext 2>/dev/null | sed 's#^/Library/Extensions/##' | tr '\n' ' '
echo
echo "gpu bundles    :"
ls /Library/GPUBundles 2>/dev/null | tr '\n' ' '
echo
echo "firmware       :"
ls /Library/NullMoth/nvfw/nvidia 2>/dev/null | tr '\n' ' '
echo
echo "loaded (kextstat):"
kextstat 2>/dev/null | grep -i -E 'nvm|nvidia' || echo "(driver not loaded yet - needs a reboot)"
echo
echo "live boot-args : $(sysctl -n kern.bootargs)"
echo
echo "PHASE 1 DONE. Do not reboot yet - wait for the next instructions."
'''

data = script.replace("\r\n", "\n").encode("utf-8")
path = r"E:\mcode-install32.sh"
with open(path, "wb") as f:
    f.write(data)
print("wrote", path, len(data), "bytes; BOM:", data[:3] == b"\xef\xbb\xbf")
print("CRLF present:", b"\r\n" in data)
