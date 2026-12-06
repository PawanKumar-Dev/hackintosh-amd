#!/bin/bash
echo "=== sudo over ssh works? ==="
sudo -n true && echo "  YES: passwordless sudo is active" || echo "  NO"
echo
echo "=== sudoers file validity ==="
sudo visudo -c -f /etc/sudoers.d/pk-nopasswd 2>&1 | tail -3
sudo ls -l /etc/sudoers.d/pk-nopasswd
echo
echo "=== files changed in the last 45 min (excluding caches) ==="
sudo find /Library /private/var/root /Users/pk/Library -mmin -45 -type f 2>/dev/null \
  | grep -v -e '/Caches' -e 'Containers' -e '/Logs/' -e 'corecaptured' -e 'knowledgeC' \
  | head -40
echo
echo "=== realtek / wlan files anywhere in the usual places ==="
sudo find /Library /private/var/root /Users/pk -iname '*wlan*' -o -iname '*realtek*' -o -iname '*.rtl' 2>/dev/null | head -30
echo
echo "=== the helper's permissions now ==="
ls -l /Users/pk/StatusBarApp/RtWlanHelper
echo
echo "=== IORegistry: the Realtek adapter entry ==="
ioreg -l -w0 2>/dev/null | grep -i -e rtwlan -e realtek -e '8086' | head -25
echo
echo "=== the 802.11n NIC network service ==="
sudo plutil -p /Library/Preferences/SystemConfiguration/preferences.plist 2>/dev/null | head -60
