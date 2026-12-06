#!/bin/bash
# Try the profilesState values the vendor's code distinguishes:
#   initWifiProfile:[VALID] ... / initWifiProfile:[DEFAULT] ...
# For each candidate we restart the helper so it re-reads the store and see
# whether it applies the profile and associates.
W="/Library/Application Support/WLAN"
LOG=/var/log/Wlan.SoftwareDaemon.log

for STATE in 2 3; do
  echo "############################################################"
  echo "### profilesState = $STATE"
  echo "############################################################"
  sudo cp "$W/ProfilesList.plist" "$W/ProfilesList.plist.bak-state$STATE"
  sudo plutil -replace "Pro 5G.profilesState" -integer $STATE "$W/ProfilesList.plist" 2>&1 | head -2
  echo "--- store now ---"
  sudo plutil -p "$W/ProfilesList.plist" | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/    /'
  before=$(sudo wc -l < "$LOG")
  echo "--- restarting the helper ---"
  sudo launchctl kickstart -k system/Wlan.SoftwareDaemon 2>&1 | head -2
  sleep 18
  echo "--- helper log (new lines) ---"
  sudo tail -n +$((before + 1)) "$LOG" | sed 's/^/    /'
  echo "--- link ---"
  ifconfig en1 | grep -E 'inet |status' | sed 's/^/    /'
  echo "--- did the app rewrite the store? ---"
  sudo ls -l "$W/ProfilesList.plist" | sed 's/^/    /'
  echo
done
echo "RESTORE-ORIGINAL"
sudo cp "$W/ProfilesList.plist.bak-state2" "$W/ProfilesList.plist" 2>/dev/null
sudo plutil -replace "Pro 5G.profilesState" -integer 1 "$W/ProfilesList.plist" 2>/dev/null
sudo plutil -p "$W/ProfilesList.plist" | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/  /'
