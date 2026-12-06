#!/bin/bash
LOG=/Users/pk/Library/Logs/WlanAC.err.log
LOG2=/Users/pk/Library/Logs/WlanAC.log
: > /tmp/full.log
: > /tmp/full2.log
echo "== restart the app, capture everything =="
launchctl kickstart -k gui/501/WlanAC >/dev/null 2>&1
sleep 14
cp "$LOG" /tmp/full.log 2>/dev/null
cp "$LOG2" /tmp/full2.log 2>/dev/null
echo "--- stderr: the whole startup, unfiltered ---"
cat /tmp/full.log
echo
echo "--- stdout ---"
cat /tmp/full2.log
echo
echo "--- any socket / mach / profile related lines ---"
grep -i -e socket -e mach -e cfmessage -e port -e profile -e connect -e fail -e error -e denie -e permission /tmp/full.log | sed 's/^/  /'
