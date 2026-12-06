#!/bin/bash
# Watch the app's log live for 4 minutes, printing new lines as they appear.
LOG=/Users/pk/Library/Logs/WlanAC.err.log
LOG2=/Users/pk/Library/Logs/WlanAC.log
END=$(( $(date +%s) + 240 ))
last=$(wc -l < "$LOG" 2>/dev/null || echo 0)
last2=$(wc -l < "$LOG2" 2>/dev/null || echo 0)
echo "watching from line $last / $last2 ..."
while [ "$(date +%s)" -lt "$END" ]; do
  sleep 4
  n=$(wc -l < "$LOG" 2>/dev/null || echo 0)
  if [ "$n" -gt "$last" ]; then
    tail -n +$((last + 1)) "$LOG" | grep -v -e 'nvrm' -e 'Enterprise' | sed 's/^/  /'
    last=$n
  fi
  n2=$(wc -l < "$LOG2" 2>/dev/null || echo 0)
  if [ "$n2" -gt "$last2" ]; then
    tail -n +$((last2 + 1)) "$LOG2" | sed 's/^/  [out] /'
    last2=$n2
  fi
done
echo "=== watch ended ==="
echo "--- store + aux after ---"
sudo ls -l "/Library/Application Support/WLAN/" | sed 's/^/  /'
sudo ls -l "/Library/Application Support/WLAN/com.realtek.utility.wifi/" | sed 's/^/  /'
