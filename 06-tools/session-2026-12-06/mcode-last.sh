#!/bin/bash
set -u
G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "== is our old daemon disabled (so it cannot fight the vendor helper)? =="
sudo launchctl print-disabled system 2>/dev/null | grep -i mcode | sed 's/^/  /'
echo "  (empty = not disabled)"
if ! sudo launchctl print-disabled system 2>/dev/null | grep -qi 'com.mcode.wifi.*true'; then
  echo "  -> parking the plist so launchd cannot load it at boot"
  sudo mv /Library/LaunchDaemons/com.mcode.wifi.plist \
          "/Library/LaunchDaemons/com.mcode.wifi.plist.disabled-$(date +%Y%m%d-%H%M%S)"
fi
ls -l /Library/LaunchDaemons/ | grep -i mcode | sed 's/^/  /'

echo
echo "== the picker entries (read with python, PlistBuddy was not showing them) =="
sudo mkdir -p /private/tmp/efi
mount | grep -q "on /private/tmp/efi " || sudo mount_msdos /dev/disk0s1 /private/tmp/efi >/dev/null 2>&1
sudo python3 - <<'PY'
import plistlib
for tag in ("EFI/BOOT", "EFI/OC"):
    p = "/private/tmp/efi/%s/config.plist" % tag
    d = plistlib.load(open(p, "rb"))
    print("  --", tag)
    print("     entries :", [(e.get("Name"), e.get("Path", "")[:40]) for e in d["Misc"]["Boot"].get("Entries", [])])
    print("     HideAux :", d["Misc"]["Boot"].get("HideAuxiliary"), " ScanPolicy:", d["Misc"]["Security"].get("ScanPolicy"))
    print("     csr     : 0x%04X" % int.from_bytes(d["NVRAM"]["Add"]["7C436110-AB2A-4BBB-A880-FE41995C9F82"]["csr-active-config"], "little"))
    print("     Delete  :", d["NVRAM"]["Delete"]["7C436110-AB2A-4BBB-A880-FE41995C9F82"])
PY
sudo diskutil unmount /dev/disk0s1 >/dev/null 2>&1

echo
echo "== remove the temporary passwordless-sudo rule =="
sudo rm -f /etc/sudoers.d/pk-nopasswd && echo "  /etc/sudoers.d/pk-nopasswd removed"
ls -l /etc/sudoers.d/ 2>/dev/null | sed 's/^/  /'
sudo visudo -c 2>&1 | tail -2 | sed 's/^/  /'

echo
echo "== final state =="
ifconfig en1 | grep -E 'inet |status' | sed 's/^/  /'
system_profiler SPDisplaysDataType 2>/dev/null | grep -E 'Chipset|VRAM|Metal' | sed 's/^/  /'
ps aux | grep -i -e RtWlanHelper -e StatusBarApp | grep -v grep | sed 's/^/  /'
echo "LAST-DONE"
