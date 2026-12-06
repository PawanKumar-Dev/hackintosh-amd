#!/bin/bash
H=/Users/pk/StatusBarApp/RtWlanHelper
A=/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp
echo "=== helper: strings mentioning paths / plist / profile / wlan ==="
strings -a "$H" 2>/dev/null | grep -i -e '/Library' -e '/Users' -e plist -e profile -e wlan -e rtwlan -e 'networksetup' -e 'sudo' | head -40
echo
echo "=== helper: usage / argument strings ==="
strings -a "$H" 2>/dev/null | grep -i -e usage -e '^-' -e 'join' -e 'connect' -e 'scan' -e 'apply' -e 'ssid' -e 'password' -e 'psk' | head -40
echo
echo "=== app: strings mentioning paths / plist / profile ==="
strings -a "$A" 2>/dev/null | grep -i -e '/Library' -e plist -e profile -e 'com.realtek' -e helper -e 'ProfilesList' -e 'PreferencesList' | head -40
echo
echo "=== app: strings mentioning connect / apply / password ==="
strings -a "$A" 2>/dev/null | grep -i -e 'joinNetwork' -e 'apply' -e 'ProfilesList' -e 'password' -e 'getPass' -e 'saveProfile' -e 'networksetup' | head -40
echo
echo "=== helper: does it talk to an ioctl / driver? ==="
strings -a "$H" 2>/dev/null | grep -i -e 'ioctl' -e 'SIOC' -e 'RTW' -e 'dev/' -e 'utsname' -e 'sysctl' -e 'net/' | head -30
echo
echo "=== the app's Info.plist bundle id + helpers ==="
plutil -p /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Info.plist 2>/dev/null | grep -i -e CFBundleIdentifier -e SMPrivileged -e Helper -e SU
echo
echo "=== launchd / login items referencing the app ==="
sudo grep -rl "StatusBarApp" /Library/LaunchDaemons /Library/LaunchAgents 2>/dev/null
ls /Users/pk/Library/LaunchAgents 2>/dev/null
echo
echo "=== the kext: what user-client / preference names does it expose? ==="
strings -a /Library/Extensions.disabled/RtWlanU.kext/Contents/MacOS/RtWlanU 2>/dev/null | grep -i -e 'preference' -e 'plist' -e 'profile' -e 'rtwlan' -e 'ssid' | head -30
ls /Library/Extensions.disabled 2>/dev/null
