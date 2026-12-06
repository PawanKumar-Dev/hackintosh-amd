#!/bin/bash
# Which top-level shape of ProfilesList.plist does the app accept?
W="/Library/Application Support/WLAN"
STORE="$W/ProfilesList.plist"
LOG=/Users/pk/Library/Logs/WlanAC.err.log
LOG2=/Users/pk/Library/Logs/WlanAC.log

sudo cp "$STORE" "$STORE.bak-shape"
PW=$(sudo plutil -extract "Pro 5G.Password" raw -o - "$STORE")

write_shape(){
  # $1 = variant name, $2 = python expression building the dict
  sudo python3 - "$1" "$PW" <<'PY'
import plistlib, sys
variant = sys.argv[1]
pw = sys.argv[2]
profile = {
    "Channel": 1,
    "NetworkType": False,
    "Password": pw,
    "PreferrAuth_Encry": 6,
    "profilesState": 1,
}
if variant == "flat":
    d = {"Pro 5G": profile}
elif variant == "realtek":
    d = {"RealtekProfiles": {"Pro 5G": profile}}
elif variant == "wifi":
    d = {"WiFiProfiles": {"Pro 5G": profile}}
elif variant == "both":
    d = {"RealtekProfiles": {"Pro 5G": profile}, "Pro 5G": profile}
with open("/Library/Application Support/WLAN/ProfilesList.plist", "wb") as f:
    plistlib.dump(d, f)
PY
}

for V in flat realtek wifi both; do
  echo "############################################"
  echo "### variant: $V"
  echo "############################################"
  write_shape "$V" "$PW"
  sudo chmod 600 "$STORE"; sudo chown root:wheel "$STORE"
  echo "--- store shape ---"
  sudo plutil -p "$STORE" | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/    /'
  before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
  launchctl kickstart -k gui/501/WlanAC 2>&1 | head -2
  sleep 12
  echo "--- new app log lines ---"
  tail -n +$((before + 1)) "$LOG" 2>/dev/null | grep -i -e 'mismatch' -e 'EnableClientUtility' -e 'initWifiProfile' -e 'ApplyTheProfile' -e 'DefaultProfile' -e 'connection item' -e 'DoDefault' -e 'WatchDog' -e 'CYC' | sed 's/^/    /'
  echo
done

echo "=== restore the flat store ==="
sudo cp "$STORE.bak-shape" "$STORE"
sudo plutil -p "$STORE" | sed -E 's/("Password" => ")[^"]*/\1<masked>/' | sed 's/^/  /'
echo "SHAPE-TEST-DONE"
