#!/bin/bash
# mcode-install-native-wifi.sh - swap the internal SSD's Wi-Fi driver to the
# native Airport kext (RTL8188EAirport), retire the vendor driver, the third
# party status bar app and the custom wifi daemon, then reboot.
#
# Run as:  sudo bash /Users/pk/mcode-install-native-wifi.sh
#
# The USB stick's EFI is NOT touched: it keeps RtWlanU/RtWlanU1827 so the
# fallback boot still has Wi-Fi if this driver misbehaves.
set -u
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
ESP=/private/tmp/efi
KEXT=/Users/pk/RTL8188EAirport.kext
TS=$(date +%Y%m%d-%H%M%S)

echo "== 1. sanity =="
[ -d "$KEXT" ] || { echo "STOP: $KEXT is missing"; exit 2; }
mount | grep -q 'on /private/tmp/efi ' || { echo "STOP: the ESP is not mounted"; exit 2; }
for f in /Users/pk/patched-BOOT-config.plist /Users/pk/patched-OC-config.plist; do
  [ -f "$f" ] || { echo "STOP: $f is missing (the patched configs were not uploaded)"; exit 2; }
done

echo
echo "== 2. install the kext into the EFI (both dirs) =="
for d in "$ESP/EFI/BOOT/Kexts" "$ESP/EFI/OC/Kexts"; do
  [ -d "$d" ] || { echo "  absent: $d"; continue; }
  cp -R "$KEXT" "$d/RTL8188EAirport.kext" && echo "  installed: $d/RTL8188EAirport.kext"
done

echo
echo "== 3. install the patched OpenCore configs =="
for pair in "/Users/pk/patched-BOOT-config.plist $ESP/EFI/BOOT/config.plist" \
            "/Users/pk/patched-OC-config.plist  $ESP/EFI/OC/config.plist"; do
  set -- $pair
  [ -f "$2" ] || { echo "  absent target: $2"; continue; }
  cp "$2" "$2.bak-nativewifi-$TS" && cp "$1" "$2" && echo "  $2  (backup: $(basename "$2").bak-nativewifi-$TS)"
done

echo
echo "== 4. move the vendor kext out of /Library/Extensions (it would fight the new driver) =="
for k in RtWlanU RtWlanU1827; do
  if [ -d "/Library/Extensions/$k.kext" ]; then
    mkdir -p /Library/Extensions.disabled
    mv "/Library/Extensions/$k.kext" "/Library/Extensions.disabled/$k.kext.disabled-$TS" && echo "  disabled: $k.kext"
  else
    echo "  not present: $k.kext"
  fi
done
touch /Library/Extensions 2>/dev/null || true

echo
echo "== 5. retire the third party status bar app and the custom wifi daemon =="
osascript -e 'tell application "System Events" to delete login item "StatusBarApp"' 2>&1 | sed 's/^/  /'
launchctl bootout system/com.mcode.wifi 2>&1 | sed 's/^/  /'
if [ -f /Library/LaunchDaemons/com.mcode.wifi.plist ]; then
  mv /Library/LaunchDaemons/com.mcode.wifi.plist "/Library/LaunchDaemons/com.mcode.wifi.plist.disabled-$TS" && echo "  daemon disabled (file kept)"
fi

echo
echo "== 6. verify the installed configs =="
for f in "$ESP/EFI/BOOT/config.plist" "$ESP/EFI/OC/config.plist"; do
  echo "--- $f"
  plutil -lint "$f" | sed 's/^/  /'
  echo "  boot-args : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$f")"
  echo "  kexts:"
  /usr/libexec/PlistBuddy -c "Print :Kernel:Add" "$f" 2>/dev/null | grep 'BundlePath' | sed 's/^/    /'
done
echo "  vendor kext files still on the ESP (harmless, not injected):"
ls "$ESP/EFI/BOOT/Kexts" | grep -i rtwlan | sed 's/^/    /'

echo
echo "== 7. reboot =="
sleep 2
shutdown -r now
