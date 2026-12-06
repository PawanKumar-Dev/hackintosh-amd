#!/bin/bash
# Does the helper create its socket if it starts AFTER the app registered its
# Mach port?  App first, then helper.
echo "== restart the app =="
launchctl kickstart -k gui/501/WlanAC >/dev/null 2>&1
sleep 10
echo "== app is up =="
ps aux | grep -i StatusBarApp | grep -v grep | sed 's/^/  /'

echo
echo "== restart the helper now that the app is registered =="
before=$(wc -l < /var/log/Wlan.SoftwareDaemon.log 2>/dev/null || echo 0)
sudo launchctl kickstart -k system/Wlan.SoftwareDaemon >/dev/null 2>&1
sleep 12
echo "--- helper log (new) ---"
tail -n +$((before + 1)) /var/log/Wlan.SoftwareDaemon.log | sed 's/^/  /'
echo
echo "--- sockets ---"
ls -la /var/tmp/com.realtek.utility.* 2>&1 | sed 's/^/  /'
echo
echo "--- helper open sockets ---"
sudo lsof -p "$(pgrep -x RtWlanHelper | head -1)" 2>/dev/null | grep unix | sed 's/^/  /'
echo
echo "--- app open sockets ---"
sudo lsof -p "$(pgrep -f 'Library/Application Support/WLAN/StatusBarApp.app' | head -1)" 2>/dev/null | grep unix | sed 's/^/  /'
echo
echo "--- mach ports with 'realtek' in the name ---"
launchctl print gui/501 2>/dev/null | grep -i realtek | head -10 | sed 's/^/  /'
sudo launchctl print system 2>/dev/null | grep -i realtek | head -10 | sed 's/^/  /'
echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
echo "SOCKET-ORDER-DONE"
