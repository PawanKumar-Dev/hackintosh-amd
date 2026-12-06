#!/bin/bash
# mcode-safe-fix.sh -- one-shot recovery for the panic loop.
# Run in Safe Mode Terminal on the Mac:
#     sudo bash /Volumes/UNPLUGGED/mcode-safe-fix.sh
#
# Reports what actually panicked, switches off both suspects, and leaves
# OpenCore (on BOTH the stick and the internal SSD) ready for a clean boot.

echo "=============================================="
echo " 1. WHAT ACTUALLY PANICKED"
echo "=============================================="
for f in $(ls -t /Library/Logs/DiagnosticReports/Kernel*.panic 2>/dev/null | head -2); do
  echo "--------- $f ---------"
  head -25 "$f"
  echo "..."
done
echo
echo "--- panic logs on the stick ESP ---"
ls -lt /Volumes/EFI/panic-*.txt 2>/dev/null | head -3

echo
echo "=============================================="
echo " 2. DISABLE THE WIFI DAEMON (my bug)"
echo "=============================================="
launchctl unload /Library/LaunchDaemons/com.mcode.wifi.plist 2>/dev/null
if [ -f /Library/LaunchDaemons/com.mcode.wifi.plist ]; then
  mv /Library/LaunchDaemons/com.mcode.wifi.plist /Users/pk/mcode-wifi.plist.disabled
  echo "daemon plist moved aside"
else
  echo "daemon plist already gone"
fi
printf '#!/bin/bash\nexit 0\n' > /Users/pk/mcode-wifi-daemon.sh
chmod 700 /Users/pk/mcode-wifi-daemon.sh
echo "daemon script neutralised"

echo
echo "=============================================="
echo " 3. NVIDIA KEXTS OFF (an empty cmdline boot stays safe)"
echo "=============================================="
for k in NVRM NVAccel NVRMFB NVRMAGDC; do
  if [ -d "/Library/Extensions/$k.kext" ]; then
    mv "/Library/Extensions/$k.kext" "/Library/Extensions/$k.kext.off"
    echo "  $k.kext -> $k.kext.off"
  elif [ -d "/Library/Extensions/$k.kext.off" ]; then
    echo "  $k.kext already off"
  else
    echo "  $k.kext not present"
  fi
done

echo
echo "=============================================="
echo " 4. OPENCORE ON THE INTERNAL SSD ESP (disk0s1)"
echo "=============================================="
mkdir -p /tmp/efi
diskutil unmount force /tmp/efi >/dev/null 2>&1
if ! diskutil mount -mountPoint /tmp/efi disk0s1 >/dev/null 2>&1; then
  echo "--- fsck the FAT32 ESP, then retry ---"
  fsck_msdos -y /dev/disk0s1 2>&1 | tail -5
  diskutil mount -mountPoint /tmp/efi disk0s1 >/dev/null 2>&1 \
    || /sbin/mount_msdos /dev/disk0s1 /tmp/efi \
    || mount -t msdos /dev/disk0s1 /tmp/efi
fi
if mount | grep -q 'disk0s1'; then
  echo "internal ESP mounted:"
  ls /tmp/efi/EFI/OC/ 2>&1 | head -12
  echo "--- newest opencore log on the internal ESP ---"
  L=$(ls -t /tmp/efi/opencore-*.txt 2>/dev/null | head -1)
  if [ -n "$L" ]; then
    echo "FILE=$L"
    grep -e 'MBA:NV' -e 'Should boot from' -e 'ignored, exists' "$L" | head -12
  else
    echo "(none - this OpenCore instance does not log to its own ESP)"
  fi
  if [ -f /tmp/efi/EFI/OC/config.plist ]; then
    echo "--- patching internal ESP config (phase 1) ---"
    bash /Users/pk/mcode-oc-patch.sh /tmp/efi/EFI/OC/config.plist 1
  else
    echo "!! internal ESP has no OpenCore config"
  fi
  umount /tmp/efi
else
  echo "!! INTERNAL ESP STILL WILL NOT MOUNT - see output above"
fi

echo
echo "=============================================="
echo " 5. OPENCORE ON THE STICK ESP"
echo "=============================================="
if [ -f /Volumes/EFI/EFI/OC/config.plist ]; then
  bash /Users/pk/mcode-oc-patch.sh /Volumes/EFI/EFI/OC/config.plist 1
else
  echo "!! stick ESP not mounted - config NOT patched"
fi

echo
echo "=============================================="
echo " 6. REBOOTING IN 15 SECONDS"
echo "=============================================="
echo "The next boot should be CLEAN (no third-party kexts, empty cmdline)."
echo "Type the WiFi password once when asked, then I take over over SSH."
echo
sleep 15
shutdown -r now
