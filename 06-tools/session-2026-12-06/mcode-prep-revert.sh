#!/bin/bash
# 1. promote the app's saved profile into the vendor store
# 2. revert the internal SSD's OpenCore to the vendor Wi-Fi driver (GPU config untouched)
set -u
W="/Library/Application Support/WLAN"
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"

echo "== 1. write the profile store =="
if sudo test -f /tmp/555.plist; then
  sudo cp /tmp/555.plist "$W/ProfilesList.plist"
  sudo chown root:wheel "$W/ProfilesList.plist"
  sudo chmod 600 "$W/ProfilesList.plist"
  echo "  ProfilesList.plist written"
  sudo plutil -p "$W/ProfilesList.plist" | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/    /'
else
  echo "  /tmp/555.plist is missing - the app has not saved a profile yet"
fi
if sudo test -f /tmp/1.plist; then
  sudo cp /tmp/1.plist "$W/wifiUtility.plist"
  sudo chown root:wheel "$W/wifiUtility.plist"
  sudo chmod 600 "$W/wifiUtility.plist"
  echo "  wifiUtility.plist written (scan cache)"
fi

echo
echo "== 2. restart the app so it loads the saved profile =="
launchctl kickstart -k gui/$(id -u)/WlanAC 2>&1 | head -2
sleep 4
ps aux | grep -i StatusBarApp | grep -v grep | sed 's/^/  /'

echo
echo "== 3. mount the internal SSD ESP =="
ESP=/private/tmp/efi
sudo mkdir -p "$ESP"
if ! mount | grep -q "on $ESP "; then
  DEV=""
  for p in /dev/disk*s1; do
    info=$(diskutil info "$p" 2>/dev/null)
    [ -z "$info" ] && continue
    mp=$(echo "$info" | awk -F': *' '/Mount Point/{print $2}')
    [ "$mp" = "/Volumes/MACOSOC" ] && continue
    echo "$info" | grep -q "Volume Name: EFI" || continue
    DEV="$p"; break
  done
  echo "  EFI partition: ${DEV:-none}"
  [ -z "$DEV" ] && { echo "  STOP: no EFI partition found"; exit 2; }
  sudo mount_msdos "$DEV" "$ESP" >/tmp/mount.log 2>&1 || { echo "  mount failed:"; tail -3 /tmp/mount.log; }
  mount | grep -q "on $ESP " || { echo "  fsck + retry"; sudo fsck_msdos -y "$DEV" 2>&1 | tail -2; sudo mount_msdos "$DEV" "$ESP" >/tmp/mount.log 2>&1; }
fi
mount | grep -i "efi" | sed 's/^/  /'

echo
echo "== 4. the pre-swap configs on the ESP =="
ls -la "$ESP/EFI/BOOT/" | grep -i config | sed 's/^/  /'
ls -la "$ESP/EFI/OC/"   | grep -i config | sed 's/^/  /'

echo
echo "== 5. check the pre-swap config keeps the GPU settings =="
for d in EFI/BOOT EFI/OC; do
  b=$(ls -t "$ESP/$d"/config.plist.bak-nativewifi-* 2>/dev/null | head -1)
  echo "-- $d  (backup: $(basename "${b:-none}"))"
  [ -z "$b" ] && { echo "   no backup!"; continue; }
  echo "   boot-args: $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:boot-args" "$b")"
  csr=$(/usr/libexec/PlistBuddy -c "Print :NVRAM:Add:$G:csr-active-config" "$b" | base64 -D 2>/dev/null | xxd -p | tr -d '\n')
  echo "   csr      : 0x$csr"
  echo "   Delete   : $(/usr/libexec/PlistBuddy -c "Print :NVRAM:Delete:$G" "$b" | tr '\n' ' ')"
  echo "   HideAux  : $(/usr/libexec/PlistBuddy -c "Print :Misc:Boot:HideAuxiliary" "$b")   ScanPolicy: $(/usr/libexec/PlistBuddy -c "Print :Misc:Security:ScanPolicy" "$b")"
  echo "   kexts    : $(/usr/libexec/PlistBuddy -c "Print :Kernel:Add" "$b" | grep BundlePath | sed 's/.*= //' | tr '\n' ' ')"
done

echo
echo "== 6. the kext files still on the ESP =="
ls -1 "$ESP/EFI/OC/Kexts" 2>/dev/null | sed 's/^/  OC  /'
ls -1 "$ESP/EFI/BOOT/Kexts" 2>/dev/null | sed 's/^/  BOOT /'

echo
echo "REVERT-PREP-DONE"
