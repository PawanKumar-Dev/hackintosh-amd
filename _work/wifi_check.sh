echo "=== is the StatusBarApp running? ==="
pgrep -fl -i statusbar 2>/dev/null || echo "(not running)"
ps aux | grep -i -E 'statusbar' | grep -v grep | head -5
echo
echo "=== the app itself ==="
ls -la /Users/pk/StatusBarApp/ 2>&1 | head
ls -la /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/ 2>&1
echo
echo "=== login items ==="
osascript -e 'tell application "System Events" to get the name of every login item' 2>&1
echo
echo "=== current launch agents ==="
ls -la /Users/pk/Library/LaunchAgents/ 2>&1
echo
echo "=== how did en1 get its IP? ==="
networksetup -listallnetworkservices 2>&1
echo
echo "=== can networksetup see the Wi-Fi service? ==="
networksetup -listallhardwareports 2>&1 | grep -A3 -i '802.11'
echo
echo "=== system wifi state ==="
networksetup -getairportpower en1 2>&1
echo "DONE"
