#!/bin/bash
# mcode-wifi-daemon.sh -- keep the Realtek RTL8188EU dongle on the saved hotspot.
# Started by /Library/LaunchDaemons/com.mcode.wifi.plist (root).
#
# Same behaviour as the original, plus self-healing: if a wpa_supplicant is
# running but no IP ever appears, it is recycled and the association retried.
# (The original only started a supplicant when none was running, so a supplicant
# stuck without an address left the dongle down forever.)

CONF="/Library/Application Support/mcode-wifi/profile1x.rtl"
SUPA="/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/wpa_supplicant"
LOG="/var/log/mcode-wifi.log"
MAC="d0:37:45:c8:88:d5"
NOPIP=0            # loop iterations without an address
STALE=9            # 9 iterations * 20 s = 180 s before a running supplicant is recycled

log(){ echo "$(date '+%F %T') $*" >> "$LOG"; }

find_iface(){
  local n a
  for d in /sys/class/net/*; do
    n=$(basename "$d")
    a=$(cat "$d/address" 2>/dev/null)
    if [ "$a" = "$MAC" ]; then echo "$n"; return; fi
  done
  networksetup -listallhardwareports 2>/dev/null | awk '/802.11n NIC/{getline; print $2; exit}'
}

has_ip(){ ifconfig "$1" 2>/dev/null | grep -c 'inet '; }

while true; do
  IF=$(find_iface)
  if [ -n "$IF" ] && [ -f "$CONF" ]; then
    if [ "$(has_ip "$IF")" -eq 0 ]; then
      NOPIP=$((NOPIP+1))
      if pgrep -x wpa_supplicant >/dev/null 2>&1; then
        # a supplicant is alive but never produced an address
        if [ "$NOPIP" -ge "$STALE" ]; then
          log "no IP for $((STALE*20))s with a running supplicant - recycling it"
          pkill -x wpa_supplicant
          sleep 3
          NOPIP=0
          ifconfig "$IF" up 2>/dev/null
          "$SUPA" -Dosx -i"$IF" -c"$CONF" -B >> "$LOG" 2>&1 &
          sleep 15
          ipconfig set "$IF" DHCP 2>/dev/null
          log "dhcp requested on $IF after recycle"
        fi
      else
        NOPIP=0
        log "connecting on $IF"
        ifconfig "$IF" up 2>/dev/null
        "$SUPA" -Dosx -i"$IF" -c"$CONF" -B >> "$LOG" 2>&1 &
        sleep 15
        ipconfig set "$IF" DHCP 2>/dev/null
        log "dhcp requested on $IF"
      fi
    else
      NOPIP=0
    fi
  fi
  sleep 20
done
