#!/bin/bash
# Why does the helper never create /var/tmp/com.realtek.utility.daemon.socket?
W="/Library/Application Support/WLAN"
echo "== stop the launchd copy so it does not fight us =="
sudo launchctl bootout system/Wlan.SoftwareDaemon 2>&1 | head -2
sleep 2

echo
echo "== run the helper by hand (root) and capture EVERYTHING it says =="
rm -f /tmp/helper-manual.log
sudo sh -c 'umask 022; "/Library/Application Support/WLAN/RtWlanHelper" > /tmp/helper-manual.log 2>&1 & echo $! > /tmp/helper.pid'
sleep 10
echo "--- helper output ---"
sudo cat /tmp/helper-manual.log 2>&1 | sed 's/^/  /'
echo "--- is it alive? ---"
ps -p "$(cat /tmp/helper.pid 2>/dev/null)" 2>&1 | tail -2 | sed 's/^/  /'
echo "--- sockets it holds ---"
sudo lsof -p "$(cat /tmp/helper.pid 2>/dev/null)" 2>/dev/null | grep -E 'unix|com.realtek' | sed 's/^/  /'
echo "--- did the socket file appear? ---"
ls -la /var/tmp/com.realtek.utility.* 2>&1 | sed 's/^/  /'

echo
echo "== try again with umask 0077 (the vendor may expect 077) =="
sudo pkill -f 'Library/Application Support/WLAN/RtWlanHelper' 2>/dev/null; sleep 2
rm -f /tmp/helper-manual2.log
sudo sh -c 'umask 0077; "/Library/Application Support/WLAN/RtWlanHelper" > /tmp/helper-manual2.log 2>&1 & echo $! > /tmp/helper2.pid'
sleep 10
sudo cat /tmp/helper-manual2.log 2>&1 | tail -12 | sed 's/^/  /'
ls -la /var/tmp/com.realtek.utility.* 2>&1 | sed 's/^/  /'
sudo lsof -p "$(cat /tmp/helper2.pid 2>/dev/null)" 2>/dev/null | grep -E 'unix|com.realtek' | sed 's/^/  /'

echo
echo "== put the launchd helper back =="
sudo launchctl bootstrap system /Library/LaunchDaemons/Wlan.SoftwareDaemon.plist 2>&1 | head -2
sleep 2
sudo launchctl print system/Wlan.SoftwareDaemon 2>&1 | grep -E 'state =|pid =' | head -3 | sed 's/^/  /'
echo "SOCKET-PROBE-DONE"
