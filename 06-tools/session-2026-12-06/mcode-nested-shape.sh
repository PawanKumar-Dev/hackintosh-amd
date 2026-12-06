#!/bin/bash
# The profile table may be keyed by SSID and then by BSSID (the scan cache
# /tmp/1.plist has that shape and the helper has getPasswordForSSID:BSSIDDict:).
# Write that shape into every candidate path and see whether the app picks it up.
W="/Library/Application Support/WLAN"
STORE="$W/ProfilesList.plist"
LOG=/Users/pk/Library/Logs/WlanAC.err.log
BSSID=$(sudo plutil -extract 'Pro 5G.023561553303.Channel' raw -o - /tmp/1.plist 2>/dev/null; echo 023561553303)

PATHS=(
  "/Library/Application Support/WLAN"
  "/Library/Application Support/WLAN/com.realtek.utility.wifi"
  "/Library/Application Support"
  "/Users/pk/Library/Application Support"
  "/Users/pk"
)

echo "== write the nested (SSID -> BSSID) shape into every path =="
sudo python3 - <<'PY'
import plistlib
store = plistlib.load(open("/Library/Application Support/WLAN/ProfilesList.plist", "rb"))
pw = store["Pro 5G"]["Password"]
scan = plistlib.load(open("/tmp/1.plist", "rb"))
bssid = list(scan["Pro 5G"].keys())[0]
entry = dict(scan["Pro 5G"][bssid])
entry.update({"Password": pw, "PreferrAuth_Encry": 6, "profilesState": 1,
               "Channel": 1, "NetworkType": False})
nested = {"Pro 5G": {bssid: entry}}
paths = [
    "/Library/Application Support/WLAN/ProfilesList.plist",
    "/Library/Application Support/WLAN/com.realtek.utility.wifi/ProfilesList.plist",
    "/Library/Application Support/ProfilesList.plist",
    "/Users/pk/Library/Application Support/ProfilesList.plist",
    "/Users/pk/ProfilesList.plist",
]
for p in paths:
    with open(p, "wb") as f:
        plistlib.dump(nested, f)
    print("  wrote", p, "bssid", bssid)
PY
sudo chmod 644 /Library/Application\ Support/WLAN/ProfilesList.plist 2>/dev/null
sudo chown pk:staff "/Users/pk/Library/Application Support/ProfilesList.plist" 2>/dev/null

echo
echo "== restart the app and look for initWifiProfile / ApplyTheProfile =="
before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
launchctl kickstart -k gui/501/WlanAC >/dev/null 2>&1
sleep 13
tail -n +$((before + 1)) "$LOG" 2>/dev/null \
  | grep -i -e 'initWifiProfile' -e 'mismatch' -e 'ApplyTheProfile' -e 'EnableClientUtility' \
                -e 'connection item' -e 'DoDefault' -e 'WatchDog' -e 'ApplyProfile' | sed 's/^/  /'

echo
echo "== the helper =="
sudo tail -8 /var/log/Wlan.SoftwareDaemon.log | sed 's/^/  /'
echo
echo "=== link ==="
ifconfig en1 | grep -E 'inet |status'
echo "NESTED-TEST-DONE"
