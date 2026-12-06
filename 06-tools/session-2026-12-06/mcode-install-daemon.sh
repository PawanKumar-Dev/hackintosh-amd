#!/bin/bash
# mcode-install-daemon.sh - install the self-healing wifi daemon and restart it.
# Run as:  sudo bash /Users/pk/mcode-install-daemon.sh
set -u

NEW=/Users/pk/mcode-wifi-daemon.sh.new
CUR=/Users/pk/mcode-wifi-daemon.sh
TS=$(date +%Y%m%d-%H%M%S)

echo "== 1. back up the current daemon =="
[ -f "$CUR" ] && cp -p "$CUR" "$CUR.bak-$TS" && echo "  backup: $CUR.bak-$TS"

echo
echo "== 2. install the self-healing version =="
[ -f "$NEW" ] || { echo "STOP: $NEW is missing"; exit 2; }
cp "$NEW" "$CUR" && chmod 700 "$CUR" && echo "  installed: $CUR"
bash -n "$CUR" && echo "  syntax OK"

echo
echo "== 3. restart the daemon =="
launchctl kickstart -k system/com.mcode.wifi && echo "  kicked"
sleep 3
launchctl list | grep -i mcode || echo "  (daemon not listed - check /var/log/mcode-wifi.err)"

echo
echo "== 4. confirm the supplicant is running =="
pgrep -fl wpa_supplicant || echo "  (no supplicant yet - the daemon starts it within ~20 s)"
ifconfig en1 2>/dev/null | grep -E 'inet |status' | sed 's/^/  /'
tail -4 /var/log/mcode-wifi.log 2>/dev/null | sed 's/^/  /'

echo
echo "DAEMON-OK"
