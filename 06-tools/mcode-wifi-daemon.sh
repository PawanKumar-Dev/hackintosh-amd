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
  # 1. the hardware port of the Realtek adapter (its name carries a space,
  #    so match the whole "Hardware Port:" line instead of a field)
  local port dev
  port=$(networksetup -listallhardwareports 2>/dev/null \
          | sed -n 's/^Hardware Port: *//p' \
          | grep -i -m1 -e '802\.11n' -e 'Wireless' -e 'Wi-Fi')
  if [ -n "$port" ]; then
    dev=$(networksetup -listallhardwareports 2>/dev/null \
          | awk -v p="Hardware Port: $port" '$0==p{f=1;next} f&&/^Device:/{print $2;exit}')
    if [ -n "$dev" ] && ifconfig "$dev" >/dev/null 2>&1; then echo "$dev"; return; fi
  fi
  # 2. any interface that carries the dongle's MAC
  local i a
  for i in $(ifconfig -l 2>/dev/null); do
    a=$(ifconfig "$i" 2>/dev/null | awk '/ether /{print $2}')
    [ "$a" = "$MAC" ] && { echo "$i"; return; }
  done
  # 3. last resort: the first en* that is up
  for i in $(ifconfig -l 2>/dev/null | tr ' ' '\n' | grep '^en'); do
    if ifconfig "$i" 2>/dev/null | grep -q 'status: active'; then echo "$i"; return; fi
  done
}

has_ip(){ ifconfig "$1" 2>/dev/null | grep -c 'inet '; }

while true; do
  IF=$(find_iface)
  if [ -z "$IF" ]; then
    # log the state once, not every 20 s
    if [ "${LAST:-}" != "none" ]; then
      LAST=none
      log "no Wi-Fi interface found - hardware ports: $(networksetup -listallhardwareports 2>/dev/null | sed -n 's/^Hardware Port: *//p' | tr '\n' '|')"
      log "interfaces: $(ifconfig -l 2>/dev/null | tr ' ' ' ')"
    fi
  elif [ "${LAST:-}" != "$IF" ]; then
    LAST="$IF"
    log "using interface $IF"
  fi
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
