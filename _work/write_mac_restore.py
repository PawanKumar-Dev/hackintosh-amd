import os

mac_script = r'''#!/bin/bash
# restore-stick-safe.sh - put the USB stick's OpenCore back to the known-good
# baseline (NO GPU boot-args: no nvfb=1 / nvaccel=1 / amfi=0x80 / nvrmsettle).
# The stick must be plugged into the Mac and mounted at /Volumes/MACOSOC.
#
# Run as:  bash /Volumes/MACOS-SETUP/safe-baseline/restore-stick-safe.sh
#
# Why: the 1401 app rewrites boot-args in EVERY OpenCore it finds on every
# macOS launch, so it can re-arm the GPU args on the stick. This puts the
# stick back to "always bootable, never experimental".
set -u

SRC="/Volumes/MACOS-SETUP/safe-baseline"
ESP="/Volumes/MACOSOC"

if [ ! -d "$ESP/EFI/BOOT" ]; then
    echo "STOP: $ESP is not mounted - is the USB stick plugged in?"
    exit 2
fi
for f in "$SRC/BOOT-config.plist" "$SRC/OC-config.plist"; do
    [ -f "$f" ] || { echo "STOP: baseline missing: $f"; exit 2; }
done

cp "$SRC/BOOT-config.plist" "$ESP/EFI/BOOT/config.plist" || exit 1
cp "$SRC/OC-config.plist"  "$ESP/EFI/OC/config.plist"  || exit 1

if grep -q 'nvfb=1' "$ESP/EFI/BOOT/config.plist"; then
    echo "WARN: nvfb=1 still present in the restored config - inspect before booting."
else
    echo "OK: stick restored to the safe baseline, no nvfb=1."
fi
echo "The stick is now the known-good fallback. Experiment on the internal SSD instead."
'''

data = mac_script.replace("\r\n", "\n").encode("utf-8")
out = r"C:\Projects\hackintosh-amd\_work\restore-stick-safe.sh"
with open(out, "wb") as f:
    f.write(data)
print("wrote", out, len(data), "bytes; BOM:", data[:3] == b"\xef\xbb\xbf", "CRLF:", b"\r\n" in data)
