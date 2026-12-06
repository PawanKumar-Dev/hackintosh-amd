#!/bin/bash
# Where does the profile table actually live, and under which key?
W="/Library/Application Support/WLAN"
AUX="$W/com.realtek.utility.wifi/wifiUtility.plist"
STORE="$W/ProfilesList.plist"
LOG=/Users/pk/Library/Logs/WlanAC.err.log

sudo cp "$AUX" "$AUX.bak"
sudo cp "$STORE" "$STORE.bak"

PW=$(sudo plutil -extract "Pro 5G.Password" raw -o - "$STORE")

run_variant(){
  # $1 = label, $2 = python builder for the aux dict
  echo "#################################################"
  echo "### $1"
  echo "#################################################"
  sudo python3 - "$2" "$PW" <<'PY'
import plistlib, sys
mode = sys.argv[1]
pw = sys.argv[2]
profile = {"Channel": 1, "NetworkType": False, "Password": pw,
           "PreferrAuth_Encry": 6, "profilesState": 1}
base = {"Last Network": "Pro 5G", "StatusBarAppLanguage": ["English"]}
if mode == "aux_wifi":
    base["WiFiProfiles"] = {"Pro 5G": profile}
elif mode == "aux_realtek":
    base["RealtekProfiles"] = {"Pro 5G": profile}
elif mode == "aux_both":
    base["WiFiProfiles"] = {"Pro 5G": profile}
    base["RealtekProfiles"] = {"Pro 5G": profile}
elif mode == "aux_flat":
    base["Pro 5G"] = profile
elif mode == "aux_profileslist":
    base["ProfilesList"] = {"Pro 5G": profile}
with open("/Library/Application Support/WLAN/com.realtek.utility.wifi/wifiUtility.plist", "wb") as f:
    plistlib.dump(base, f)
PY
  sudo chown pk:staff "$AUX"; sudo chmod 664 "$AUX"
  before=$(wc -l < "$LOG" 2>/dev/null || echo 0)
  launchctl kickstart -k gui/501/WlanAC 2>&1 | head -2
  sleep 12
  echo "--- new app log ---"
  tail -n +$((before + 1)) "$LOG" 2>/dev/null | grep -v -e 'nvrm' -e 'InitClientUtility' -e 'Enterprise' -e 'RestoreNic' -e 'ParseInf' -e 'appearance' -e 'preferredLang' -e 'System locale' -e 'localizations' -e 'languArray' -e 'initWithPath' -e 'Bundle' -e 'MachineName' -e 'osKernel' -e 'U2U3' -e 'GetSystemUSB3' -e 'countryCode' -e 'Missmatch' | sed 's/^/    /'
  echo
}

run_variant "aux + WiFiProfiles key" aux_wifi
run_variant "aux + RealtekProfiles key" aux_realtek
run_variant "aux + both keys" aux_both
run_variant "aux + flat SSID key" aux_flat
run_variant "aux + ProfilesList key" aux_profileslist

echo "=== restore ==="
sudo cp "$AUX.bak" "$AUX"; sudo chown pk:staff "$AUX"; sudo chmod 664 "$AUX"
sudo plutil -p "$AUX" | sed 's/^/  /'
echo "KEY-TEST-DONE"
