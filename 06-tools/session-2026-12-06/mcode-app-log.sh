#!/bin/bash
# Give the app a log file and restart it (detached, so an SSH drop cannot kill it)
AG=/Users/pk/Library/LaunchAgents/WlanAC.plist
/usr/libexec/PlistBuddy -c "Delete :StandardOutPath" "$AG" 2>/dev/null
/usr/libexec/PlistBuddy -c "Delete :StandardErrorPath" "$AG" 2>/dev/null
/usr/libexec/PlistBuddy -c "Add :StandardOutPath string /var/log/WlanAC.log" "$AG" 2>/dev/null
/usr/libexec/PlistBuddy -c "Add :StandardErrorPath string /var/log/WlanAC.err.log" "$AG" 2>/dev/null
plutil -lint "$AG"

cat > /Users/pk/mcode-app-restart.sh <<'INNER'
#!/bin/bash
OUT=/tmp/mcode-app-run.log
: > "$OUT"
{
echo "=== restart at $(date '+%F %T') ==="
echo "--- store before ---"
sudo ls -l "/Library/Application Support/WLAN/" >> "$OUT" 2>&1
echo "--- restarting the app ---"
launchctl kickstart -k gui/501/WlanAC >> "$OUT" 2>&1
sleep 12
echo "--- app stdout/stderr ---"
sudo cat /var/log/WlanAC.log 2>&1 | tail -60 >> "$OUT"
sudo cat /var/log/WlanAC.err.log 2>&1 | tail -60 >> "$OUT"
echo "--- store after ---"
sudo ls -l "/Library/Application Support/WLAN/" >> "$OUT" 2>&1
echo "--- link ---"
ifconfig en1 2>&1 | grep -E 'inet |status' >> "$OUT"
echo "--- processes ---"
ps aux | grep -i -e StatusBarApp -e RtWlanHelper -e wpa_supplicant | grep -v grep >> "$OUT"
echo "=== done $(date '+%F %T') ===" >> "$OUT"
INNER
chmod +x /Users/pk/mcode-app-restart.sh
nohup bash /Users/pk/mcode-app-restart.sh > /tmp/mcode-app-restart.out 2>&1 &
sleep 3
echo "launched detached"
