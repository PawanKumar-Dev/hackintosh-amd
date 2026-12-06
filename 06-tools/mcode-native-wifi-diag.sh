#!/bin/bash
# mcode-native-wifi-diag.sh - read-only diagnosis of the native RTL8188EAirport
# driver on the internal SSD (nothing is changed by this script).
#
# Run as:  bash /Users/pk/mcode-native-wifi-diag.sh
set -u

echo "== 1. which Wi-Fi kexts are loaded? =="
kmutil showloaded --list-only 2>/dev/null | grep -i -e zekri -e RTL8188 -e Rtwlan

echo
echo "== 2. is the dongle visible on the USB bus? =="
ioreg -p IOUSB -w0 2>/dev/null | grep -i -e 0bda -e 8179 -e 'USB Product Name' -e 'USB Vendor Name'

echo
echo "== 3. interfaces and network services =="
ifconfig -l
networksetup -listallnetworkservices

echo
echo "== 4. driver log, last 3 hours =="
log show --last 3h --style compact 2>/dev/null \
  | grep -i -e rtl8188 -e airportitlwm -e zekri | tail -40

echo
echo "== 5. driver log, last 30 minutes =="
log show --last 30m --style compact 2>/dev/null \
  | grep -i -e rtl8188 -e airportitlwm | tail -20
