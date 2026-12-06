#!/bin/bash
# mcode-native-wifi-reload.sh - restart the native RTL8188EAirport driver so it
# re-scans the USB bus with the dongle already plugged in.
#
# macOS 15 has no "kmutil uninstall"; the subcommand is "unload" and the bundle
# selector is -b/--bundle-identifier.
#
# Run as:  bash /Users/pk/mcode-native-wifi-reload.sh
set -u
B=io.github.zekri.RTL8188EAirport

echo "== 1. before =="
ifconfig -l
kmutil showloaded --list-only 2>/dev/null | grep -i -e zekri -e RTL8188

echo
echo "== 2. unload the driver =="
sudo kmutil unload -b "$B" 2>&1 | tail -3
sleep 5

echo
echo "== 3. load it again (the dongle is already on the bus) =="
sudo kmutil load -b "$B" 2>&1 | tail -3
sleep 8

echo
echo "== 4. after =="
ifconfig -l
networksetup -listallnetworkservices
log show --last 2m --style compact 2>/dev/null | grep -i -e rtl8188 -e airportitlwm | tail -20
echo
echo "if wlan0 appeared: the driver attaches when it is loaded after USB"
echo "enumeration - a LaunchDaemon can do that on every boot."
