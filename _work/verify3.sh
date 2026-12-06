echo "=== audio device (current boot runs alcid=1) ==="
system_profiler SPAudioDataType 2>&1 | head -30
echo
echo "=== ioreg HDA codec ==="
ioreg -l 2>/dev/null | grep -i -m4 -E 'AppleHDA|AppleALC|codec-id|IOHDAAddress' | head -8
echo
echo "=== newest internal OpenCore log: which OpenCore/args/path ==="
L=$(ls -t /tmp/efi/opencore-*.txt 2>/dev/null | head -1)
echo "log: $L"
grep -m3 -E 'Booter path|Storage root|Loaded configuration' "$L"
grep -m2 -E 'boot-path' "$L"
grep -m2 -E 'boot-args' "$L" | head -3
echo
echo "=== how many opencore logs on this ESP, newest 3 + oldest 1 ==="
ls -1 /tmp/efi/opencore-*.txt | wc -l
ls -lt /tmp/efi/opencore-*.txt | head -3
ls -lt /tmp/efi/opencore-*.txt | tail -1
echo
echo "=== any ESP file newer than 16:51 today? ==="
find /tmp/efi -maxdepth 1 -newermt '2026-12-05 16:51' -print 2>/dev/null | head -10
echo
echo "=== is the mount writable by pk? ==="
touch /tmp/efi/.mcode-writetest 2>&1 && echo "WRITABLE" && rm -f /tmp/efi/.mcode-writetest || echo "NOT writable"
echo "DONE"
