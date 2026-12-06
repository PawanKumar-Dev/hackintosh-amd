#!/bin/bash
# The APP is what reads the profile table, so every variant needs an app restart.
W="/Library/Application Support/WLAN"
AUX="$W/com.realtek.utility.wifi/wifiUtility.plist"
STORE="$W/ProfilesList.plist"
LOG=/Users/pk/Library/Logs/WlanAC.err.log

sudo cp "$AUX" "$AUX.bak2"; sudo cp "$STORE" "$STORE.bak2"
PW=$(sudo plutil -extract "Pro 5G.Password" raw -o - "$STORE")

variant(){
  sudo python3 - "$1" "$PW" <<'PY'
import plistlib, sys
mode, pw = sys.argv[1], sys.argv[2]
prof = {"Channel": 1, "NetworkType": False, "Password": pw,
        "PreferrAuth_Encry": 6, "profilesState": 1}
store = {"Pro 5G": dict(prof)}
aux = {"Last Network": "Pro 5G", "StatusBarAppLanguage": ["English"]}
if mode == "state2":   store["Pro 5G"]["profilesState"] = 2
if mode == "state3":   store["Pro 5G"]["profilesState"] = 3
if mode == "state4":   store["Pro 5G"]["profilesState"] = 4
if mode == "defaultkey":
    store["DefaultProfile"] = "Pro 5G"
    store["CurrentDefaultProfile"] = "Pro 5G"
if mode == "auxdefault":
    aux["DefaultProfile"] = "Pro 5G"
    aux["CurrentDefaultProfile"] = "Pro 5G"
if mode == "auxprofiles":
    aux["Profiles"] = {"Pro 5G": prof}
if mode == "auxprofiletable":
    aux["ProfileTable"] = {"Pro 5G": prof}
for path, obj in (("/Library/Application Support/WLAN/ProfilesList.plist", store),
                  ("/Library/Application Support/WLAN/com.realtek.utility.wifi/wifiUtility.plist", aux)):
    with open(path, "wb") as f:
        plistlib.dump(obj, f)
PY
  sudo chmod 600 "$STORE"; sudo chown root:wheel "$STORE"
  sudo chmod 664 "$AUX"; sudo chown pk:staff "$AUX"
  before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
  launchctl kickstart -k gui/501/WlanAC >/dev/null 2>&1
  sleep 11
  out=$(tail -n +$((before + 1)) "$LOG" 2>/dev/null \
        | grep -i -e 'mismatch' -e 'EnableClientUtility' -e 'ApplyTheProfile' -e 'initWifiProfile' \
                     -e 'DoDefault' -e 'WatchDog' -e 'CYC' -e 'connection item' -e 'setApplyProfileInfo')
  echo "--- $1 ---"
  echo "$out" | sed 's/^/    /'
  if echo "$out" | grep -qi 'mismatch'; then
    echo "    => still mismatched"
  else
    echo "    => NO MISMATCH - this variant works"
  fi
  echo
}

for V in state2 state3 state4 defaultkey auxdefault auxprofiles auxprofiletable; do
  variant "$V"
done

echo "=== restore ==="
sudo cp "$AUX.bak2" "$AUX"; sudo chown pk:staff "$AUX"; sudo chmod 664 "$AUX"
sudo cp "$STORE.bak2" "$STORE"; sudo chown root:wheel "$STORE"; sudo chmod 600 "$STORE"
echo "STATE-TEST-DONE"
