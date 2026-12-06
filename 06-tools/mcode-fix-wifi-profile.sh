#!/bin/bash
# mcode-fix-wifi-profile.sh - rebuild the wpa_supplicant profile from the
# credentials on the stick, restart the vendor supplicant and report what
# happened. Used when the supplicant reaches "Unauthorized" / "EAP DISABLED",
# i.e. it sees the adapter but never associates.
#
# Run on the Mac as:
#   sudo bash /Volumes/MACOS-SETUP/mcode-fix-wifi-profile.sh
#
# The password is never printed: the report only shows the SSID and a
# masked profile.
set -u
STICK=/Volumes/MACOS-SETUP
CRED="$STICK/wifi-connect.txt"
CONF="/Library/Application Support/mcode-wifi/profile1x.rtl"
SUPA="/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/wpa_supplicant"
LOG=/var/log/mcode-wifi.log
TS=$(date +%Y%m%d-%H%M%S)
OUT="$STICK/mcode-fix-$TS.txt"

echo "reading the credentials from $CRED"
[ -f "$CRED" ] || { echo "STOP: $CRED is missing"; exit 2; }
[ -x "$SUPA" ] || { echo "STOP: $SUPA is missing"; exit 2; }

SSID=""
PSK=""
while IFS= read -r line; do
  case "$line" in
    [Nn]etwork*=*)  SSID="${line#*=}" ;;
    [Pp]assword*=*) PSK="${line#*=}" ;;
  esac
done < "$CRED"
SSID="$(printf '%s' "$SSID" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
PSK="$(printf '%s'  "$PSK"  | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')"
if [ -z "$SSID" ] || [ -z "$PSK" ]; then
  echo "STOP: could not read Network/Password from $CRED"
  exit 2
fi
echo "  SSID : $SSID"
echo "  PSK  : <${#PSK} characters, not shown>"

mkdir -p "$(dirname "$CONF")"
[ -f "$CONF" ] && cp -p "$CONF" "$CONF.bak-$TS" && echo "  backed up the old profile to $(basename "$CONF").bak-$TS"

IF=""
for i in en1 en2 en3 en0; do
  if ifconfig "$i" 2>/dev/null | grep -q 'status: active'; then IF="$i"; break; fi
done
[ -z "$IF" ] && IF=en1
echo "  interface: $IF"

has_ip(){ ifconfig "$1" 2>/dev/null | grep -c 'inet '; }

run_variant(){
  # $1 = profile file, $2 = label
  local prof="$1" label="$2"
  echo
  echo "== trying profile: $label =="
  pkill -x wpa_supplicant 2>/dev/null
  sleep 2
  ifconfig "$IF" up 2>/dev/null
  "$SUPA" -Dosx -i"$IF" -c"$prof" -B >> "$LOG" 2>&1 &
  sleep 18
  ipconfig set "$IF" DHCP 2>/dev/null
  sleep 12
  local n
  n=$(has_ip "$IF")
  echo "  addresses on $IF: $n"
  ifconfig "$IF" 2>/dev/null | grep 'inet ' | sed 's/^/  /'
  tail -25 "$LOG" 2>/dev/null | sed 's/^/  | /'
  [ "$n" -gt 0 ]
}

# variant A: pin the 2.4 GHz band (this dongle is 2.4 GHz only, the SSID says 5G)
printf 'network={\n\tssid="%s"\n\tpsk="%s"\n\tkey_mgmt=WPA-PSK\n\tfrequency=2\n}\n' "$SSID" "$PSK" > "$CONF"
run_variant "$CONF" "2.4 GHz pinned" && WIN="2.4 GHz pinned"

# variant B: no band pin
if [ -z "${WIN:-}" ]; then
  printf 'network={\n\tssid="%s"\n\tpsk="%s"\n\tkey_mgmt=WPA-PSK\n}\n' "$SSID" "$PSK" > "$CONF"
  run_variant "$CONF" "no band pin" && WIN="no band pin"
fi

{
echo "=== mcode wifi profile fix $(date '+%F %T') ==="
echo "SSID        : $SSID"
echo "PSK length  : ${#PSK}"
echo "interface   : $IF"
echo "winner      : ${WIN:-none - the dongle did not associate with either profile}"
echo
echo "--- profile in use (masked) ---"
sed 's/\(psk=.*\)/psk=<masked>/' "$CONF"
echo
echo "--- addresses ---"
ifconfig "$IF" 2>/dev/null | grep 'inet ' | sed 's/^/  /'
echo
echo "--- wpa_supplicant log (last 120 lines) ---"
tail -120 "$LOG" 2>/dev/null
echo
echo "--- daemon log (last 40 lines) ---"
tail -40 "$LOG" 2>/dev/null
echo "=== end ==="
} > "$OUT" 2>&1

echo
echo "report saved: $OUT"
URL=$(curl -s --max-time 60 --data-binary @"$OUT" https://paste.rs 2>/dev/null)
case "$URL" in
  http*) echo "paste url: $URL" ;;
  *)     echo "paste url: <none - still no internet>" ;;
esac
echo "MCODE-FIX-DONE"
