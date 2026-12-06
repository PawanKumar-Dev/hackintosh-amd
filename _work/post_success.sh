G="7C436110-AB2A-4BBB-A880-FE41995C9F82"
echo "=== 1. boot identity and args ==="
nvram 4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:boot-path 2>&1 | tr -d '\000'
sysctl -n kern.bootargs
echo "flag now: $(nvram $G:nullmoth-remove 2>&1 | tr -d '\000')"
echo
echo "=== 2. driver kexts loaded ==="
kmutil showloaded --list-only 2>/dev/null | grep -i nullmoth
echo
echo "=== 3. THE display (VRAM + Metal) ==="
system_profiler SPDisplaysDataType 2>&1
echo
echo "=== 4. IONDRVFramebuffer must be gone now (driver claims the match category) ==="
ioreg -c IONDRVFramebuffer 2>/dev/null | grep -c 'IONDRVFramebuffer' || echo 0
echo "--- GPU node + framebuffer ---"
ioreg -r -n GFX0 -l -w0 2>/dev/null | grep -i -E '"model"|compatible|attached-gpu-control-path|class-code|device-id' | head -8
echo "--- NVIDIA framebuffer class present? ---"
ioreg -c NVRMNVDAFramebuffer -l -w0 2>/dev/null | grep -m8 -E 'IOFBModes|DisplaySurface Size|NVRMTiming|"IOFBDependent"' | head -8
ioreg -l -w0 2>/dev/null | grep -o -E 'NVRMNVDAFramebuffer|IONDRVFramebuffer|NVRMBootFB|AGPMController' | sort | uniq -c
echo
echo "=== 5. IOAccel (the accelerator WindowServer composites through) ==="
ioreg -l -w0 2>/dev/null | grep -o -E '"IOAccelContext2"=1|"IOAccelChannel2"=1|"IOAccelDevice"=1|"IOAccelSubmitter2"=1|"IOAccelShared2"=1|"IOAccelLegacyDisplayPipe"=1' | sort | uniq -c
echo
echo "=== 6. Metal plugin + shader caches ==="
ls /Library/GPUBundles/
ls -ld /Library/GPUBundles/nvmtl/aircache /Library/GPUBundles/nvmtl/spvcache 2>&1
ls -l /Library/GPUBundles/nvmtl/aircache 2>/dev/null | head -3
echo
echo "=== 7. WindowServer: metal device / compositor ==="
log show --last 20m --style compact --predicate 'process == "WindowServer"' 2>/dev/null | grep -i -E 'metal|compositor|MetalDevice|GPU' | head -12
echo
echo "=== 8. driver kernel messages this boot ==="
log show --last 20m --style compact --predicate 'process == "kernel"' 2>/dev/null | grep -i -E 'NVRM|NVAccel|AGDC|fb:' | head -25
echo
echo "=== 9. driver's bootguard verdict ==="
tail -4 /Library/NullMoth/bootguard.log 2>&1
echo
echo "=== 10. Metal device visible to a client? ==="
system_profiler SPDisplaysDataType 2>&1 | grep -i -E 'Metal|VRAM|Chipset|Resolution'
echo "DONE"
