echo "=== 1. the app's preference domains (profilesState lives in one of these) ==="
for d in com.realtek.utility.statusbar com.realtek.utility.wifi com.realtek.utility.daemon com.realtek.utility; do
  echo "--- $d"
  defaults read "$d" 2>&1 | head -25
done
echo
echo "=== 2. any preferences plists of the app ==="
ls -la /Users/pk/Library/Preferences/ 2>/dev/null | grep -i -E 'realtek|statusbar|mcode|wifi'
ls -la /Library/Preferences/ 2>/dev/null | grep -i -E 'realtek|statusbar|mcode|wifi'
echo
echo "=== 3. the menu titles (English.lproj) ==="
strings -a /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Resources/English.lproj/Localizable.strings 2>/dev/null | head -40
echo
echo "=== 4. the nib's menu item titles ==="
tr -c '[:print:]' '\n' < /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Resources/English.lproj/MainMenu.nib 2>/dev/null | grep -E '^[A-Z][A-Za-z ]{3,40}$' | sort -u | head -40
echo
echo "=== 5. what the app calls its stored profile state ==="
for b in /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp /Users/pk/StatusBarApp/RtWlanHelper; do
  echo "--- $(basename $b)"
  tr -c '[:print:]' '\n' < "$b" 2>/dev/null | grep -i -E 'profilesState|initWifiProfiles|CurrentDefaultProfile|storeWiFiProfile|hasProfileForSSID|getPasswordForSSID|wifiUtility' | head -12
done
