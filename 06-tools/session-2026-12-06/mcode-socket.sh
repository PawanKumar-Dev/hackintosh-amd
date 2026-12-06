#!/bin/bash
echo "=== the vendor sockets right now ==="
ls -la /var/tmp/com.realtek.utility.* 2>&1
echo
echo "=== helper (pid $(pgrep -x RtWlanHelper | head -1)) open files/sockets ==="
sudo lsof -p "$(pgrep -x RtWlanHelper | head -1)" 2>/dev/null | grep -E 'unix|REG' | head -20
echo
echo "=== app open files/sockets ==="
sudo lsof -p "$(pgrep -f 'Library/Application Support/WLAN/StatusBarApp.app' | head -1)" 2>/dev/null | grep -E 'unix' | head -20
echo
echo "== restart the helper now that the app IS running =="
sudo launchctl kickstart -k system/Wlan.SoftwareDaemon 2>&1 | head -3
sleep 4
echo "--- sockets after the restart ---"
ls -la /var/tmp/com.realtek.utility.* 2>&1
echo
echo "--- helper log after the restart ---"
sudo tail -20 /var/log/Wlan.SoftwareDaemon.log
echo
echo "=== helper open sockets now ==="
sudo lsof -p "$(pgrep -x RtWlanHelper | head -1)" 2>/dev/null | grep -E 'unix' | head -20
echo
echo "=== link still up? ==="
ifconfig en1 | grep -E 'inet |status'
