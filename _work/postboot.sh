echo "=== 1. which OpenCore booted? ==="
nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>&1 | tr -d '\000'
echo
echo "=== 2. live boot-args (the decisive question) ==="
sysctl -n kern.bootargs
nvram boot-args 2>&1 | tr -d '\000' | head -2
echo
echo "=== 3. did the NVIDIA kexts load? ==="
kextstat 2>/dev/null | grep -i -E 'nvm|nvidia' || echo "(NO NVIDIA KEXTS LOADED)"
echo "--- kmutil showloaded ---"
kmutil showloaded 2>/dev/null | grep -i -E 'nvm|nvidia' || echo "(none in kernel collections)"
echo
echo "=== 4. what the display is using now ==="
system_profiler SPDisplaysDataType 2>&1 | head -30
echo
echo "=== 5. Metal / nvmtl plugin present? ==="
ioreg -l -w0 2>/dev/null | grep -i -E 'nvmtl|NVMTLDriver' | head -5 || echo "(no nvmtl in ioreg)"
ls /Library/GPUBundles 2>&1
echo
echo "=== 6. the GPU's PCI node ==="
ioreg -r -c IOPCIDevice -l -w0 2>/dev/null | grep -B3 -A10 -i '1f82' | head -40
echo
echo "=== 7. driver's own bootguard state ==="
cat /Library/NullMoth/bootguard.log 2>&1 | tail -20
echo "--- recover.log ---"
tail -20 /Library/NullMoth/recover.log 2>&1
echo "--- state files ---"
ls -la /Library/NullMoth/ | grep -i -E 'state|good|bad|guard'
echo
echo "=== 8. kernel messages about NVRM / nvrm / GPU ==="
log show --last 15m --style compact --predicate 'eventMessage CONTAINS[c] "NVRM" OR eventMessage CONTAINS[c] "nvrm" OR eventMessage CONTAINS[c] "NullMoth"' 2>/dev/null | head -40
echo
echo "=== 9. panic/boot log evidence of the driver ==="
log show --last 15m --style compact --predicate 'process == "kernel"' 2>/dev/null | grep -i -E 'nvidia|nvrm|agdc|fb' | head -20
echo
echo "=== 10. is the internal ESP mounted / are there fresh OpenCore logs? ==="
diskutil info disk0s1 | grep -E 'Mounted|Mount Point'
mount | grep efi || echo "(not mounted)"
ls -lt /tmp/efi/opencore-*.txt 2>/dev/null | head -3 || echo "(no logs visible, ESP not mounted)"
echo
echo "=== 11. boot args in NVRAM vs config; and the 1401 app's state ==="
ls -la /Library/NullMoth/state 2>&1 | head
ls /Library/NullMoth/*.json 2>&1
echo "DONE"
