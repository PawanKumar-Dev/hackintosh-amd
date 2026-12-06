echo "=== 1. every launchd job related to realtek / wifi / mcode ==="
launchctl list 2>/dev/null | grep -i -E 'realtek|mcode|wifi|wlan' || echo "(none besides the ones below)"
echo
echo "=== 2. are the Realtek helper processes running? ==="
pgrep -fl -i -E 'RtWlanHelper|realtek|StatusBarApp|wpa_supplicant' 2>&1
echo
echo "=== 3. the Realtek sockets the app talks to ==="
ls -la /var/tmp/com.realtek.utility.* 2>&1
echo
echo "=== 4. where the Realtek daemon would be installed ==="
ls /Library/LaunchDaemons/ 2>&1 | grep -i -E 'realtek|mcode' || echo "(no realtek daemon in /Library/LaunchDaemons)"
ls /Library/LaunchAgents/ 2>&1 | grep -i -E 'realtek|mcode' || echo "(no realtek agent in /Library/LaunchAgents)"
ls ~/Library/LaunchAgents/ 2>&1 | grep -i -E 'realtek|mcode' || echo "(no realtek agent in ~/Library/LaunchAgents)"
echo
echo "=== 5. the app bundle contents (does it ship its own daemon?) ==="
find /Users/pk/StatusBarApp/StatusBarApp.app -maxdepth 4 2>/dev/null | head -25
echo
echo "=== 6. does the app's menu show a state file anywhere? ==="
find /Users/pk -maxdepth 3 -newermt '2026-12-01' -name '*.plist' 2>/dev/null | head -15
echo
echo "=== 7. the link state itself (ground truth) ==="
ifconfig en1 2>/dev/null | grep -E 'inet |status' | head -4
networksetup -getinfo "802.11n NIC" 2>&1 | head -4
echo
echo "=== 8. is the app's own copy of the driver/utility present? ==="
ls -la /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/ 2>&1
