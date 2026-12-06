#!/bin/bash
# mcode-remote-diag.sh - diagnose the native RTL8188EAirport driver on the Mac
# and upload the result to a paste service, so it can be read from another
# machine (the Mac has internet via phone USB tethering but no route to it).
#
# On the Mac run:
#   curl -s -o ~/mcode-diag.sh https://paste.rs/<id> && bash ~/mcode-diag.sh
# (read-only: nothing is changed, no sudo password is asked)
set -u
OUT=/tmp/mcode-diag.txt

{
echo "=== mcode native-wifi diag $(date '+%F %T') ==="
echo
echo "### 0. all interfaces (is the phone tethering up?)"
ifconfig -a 2>/dev/null | grep -E '^[a-z0-9]+:|inet ' | head -40
echo
echo "### 1. loaded Wi-Fi kexts"
kmutil showloaded --list-only 2>/dev/null | grep -i -e zekri -e RTL8188 -e Rtwlan -e 'io.github'
echo
echo "### 2. USB bus: vendor/product ids and product strings"
ioreg -p IOUSB -w0 2>/dev/null | grep -i -e '"idVendor"' -e '"idProduct"' -e 'USB Product Name' -e 'USB Vendor Name'
echo
echo "### 3. USB host devices (is the dongle there?)"
ioreg -p IOUSB -w0 -c IOUSBHostDevice 2>/dev/null | grep -i -e 0bda -e 8179 -e 'USB Product' -e 'USB Serial'
echo
echo "### 4. USB interfaces: bInterfaceNumber / bConfigurationValue"
ioreg -p IOUSB -w0 -c IOUSBHostInterface 2>/dev/null | grep -i -e '"idVendor"' -e '"idProduct"' -e 'bInterfaceNumber' -e 'bConfigurationValue'
echo
echo "### 5. did the driver create its wrapper / controller?"
ioreg -rc IOPCIEDeviceWrapper 2>/dev/null | grep -i -e zekri -e RTL8188 -e 'IOClass' -e 'idVendor' | head -30
echo "--- AirportItlwm instances ---"
ioreg -rc AirportItlwm 2>/dev/null | head -25
echo
echo "### 6. interfaces and network services"
ifconfig -l
networksetup -listallnetworkservices 2>&1
echo
echo "### 7. /Library/Extensions"
ls -1 /Library/Extensions 2>/dev/null
echo
echo "### 8. driver log - last 3 hours"
log show --last 3h --style compact 2>/dev/null | grep -i -e rtl8188 -e airportitlwm -e zekri | tail -60
echo
echo "### 9. driver log - last 45 minutes"
log show --last 45m --style compact 2>/dev/null | grep -i -e rtl8188 -e airportitlwm | tail -30
echo
echo "### 10. boot args in effect"
sysctl -n kern.bootargs
echo
echo "=== end ==="
} > "$OUT" 2>&1

echo "---- uploading the result ----"
URL=$(curl -s --max-time 90 --data-binary @"$OUT" https://paste.rs 2>/dev/null)
case "$URL" in
  http*) : ;;
  *) URL=$(curl -s --max-time 90 -F "file=@$OUT" https://0x0.st 2>/dev/null) ;;
esac

echo
echo "PASTE-URL: $URL"
echo "$URL" > /tmp/mcode-diag-url.txt
echo "(also saved in /tmp/mcode-diag-url.txt)"
