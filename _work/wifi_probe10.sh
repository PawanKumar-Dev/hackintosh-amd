echo "=== 1. the app's windows (accessibility API) ==="
osascript -e 'tell application "System Events" to tell process "StatusBarApp" to get {name, subrole} of every window' 2>&1 | head -5
echo
echo "=== 2. the nib: window / view / controller names (the utility window) ==="
tr -c '[:print:]' '\n' < /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Resources/English.lproj/MainMenu.nib 2>/dev/null | grep -E '^[A-Z][A-Za-z0-9_]{4,45}$' | grep -i -E 'wifi|wireless|profile|util|panel|window|controller|join|remember' | sort -u | head -40
echo
echo "=== 3. all nib menu/button titles (short, capitalised words) ==="
tr -c '[:print:]' '\n' < /Users/pk/StatusBarApp/StatusBarApp.app/Contents/Resources/English.lproj/MainMenu.nib 2>/dev/null | grep -E '^[A-Z][A-Za-z0-9 ]{2,45}$' | grep -v -E 'NS|CF|^[A-Z]{2,}$' | sort -u | head -40
echo
echo "=== 4. the app's helper: what does it expose for profile storage? ==="
tr -c '[:print:]' '\n' < /Users/pk/StatusBarApp/RtWlanHelper 2>/dev/null | grep -i -E '^(Add|Delete|Set|Get|Store|Save|Load)[A-Za-z]*Profile[A-Za-z]*$|ProfilesList|wifiUtility' | sort -u | head -20
echo
echo "=== 5. is the app's link state good right now? ==="
ifconfig en1 2>/dev/null | grep -E 'inet |status' | sed 's/^/  /'
echo
echo "=== 6. the macOS side: any AirPort-style saved network for this SSID? ==="
networksetup -listpreferredwirelessnetworks en1 2>&1 | head -3
echo
echo "=== 7. the wpa profile's mtime (did the app rewrite it?) ==="
stat -f '  %Sm %Sp %Su:%Sg %N' "/Library/Application Support/mcode-wifi/profile1x.rtl" 2>&1
