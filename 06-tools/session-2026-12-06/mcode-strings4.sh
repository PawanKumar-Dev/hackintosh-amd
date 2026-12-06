#!/bin/bash
A=/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/StatusBarApp
U=/Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/UnPref
echo "=== app: every string containing Helper / Daemon / daemon ==="
strings -a "$A" 2>/dev/null | grep -i -e helper -e daemon | head -40
echo
echo "=== app: strings with a path-like shape ==="
strings -a "$A" 2>/dev/null | grep -e '/.*/' | grep -v -e 'http' -e '@' | head -40
echo
echo "=== UnPref binary strings ==="
strings -a "$U" 2>/dev/null | grep -i -e helper -e daemon -e '/Library' -e plist | head -25
echo
echo "=== the app bundle's MacOS dir ==="
ls -la /Users/pk/StatusBarApp/StatusBarApp.app/Contents/MacOS/
echo
echo "=== the helper's strings for its own base dir logic ==="
strings -a /Users/pk/StatusBarApp/RtWlanHelper 2>/dev/null | grep -n -i -e 'CmdTask' -e 'daemon' -e 'socket' -e 'argv' -e 'getenv' | head -25
