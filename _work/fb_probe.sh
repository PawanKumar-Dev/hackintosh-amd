echo "=== 1. is IONDRVSupport loaded? (it must NOT be) ==="
kextstat 2>/dev/null | grep -i -E 'iondrv' || echo "(IONDRVSupport not in kextstat)"
kmutil showloaded --list-only 2>/dev/null | grep -i -E 'iondrv' || echo "(IONDRVSupport not in kmutil)"
echo
echo "=== 2. what framebuffer is driving the display? ==="
ioreg -c IOFramebuffer -l -w0 2>/dev/null | grep -v '  | ' | head -30
echo "--- NVRMBootFB top level ---"
ioreg -c NVRMBootFB -l -w0 2>/dev/null | grep -v '  | ' | head -25
echo
echo "=== 3. any IONDRVSupport node in the IORegistry? ==="
ioreg -r -c IONDRVSupport -l -w0 2>/dev/null | head -12 || echo "(no IONDRVSupport node)"
ioreg -l -w0 2>/dev/null | grep -i -o -E 'IONDRVSupport|AppleGraphicsDeviceControl|AGPMController|IOGraphicsDevice|NVRMBootFB' | sort | uniq -c
echo
echo "=== 4. Metal present? ==="
system_profiler SPDisplaysDataType 2>/dev/null | grep -i -E 'Metal|VRAM|Vendor|Device ID'
echo
echo "=== 5. the nvmtl bundle contents ==="
ls -la /Library/GPUBundles/nvmtl/ 2>&1 | head -25
echo "--- allow file ---"
cat /Library/GPUBundles/nvmtl-allow.txt 2>&1
echo
echo "=== 6. does the driver see the card as a display card with connectors? ==="
ioreg -r -n GFX0 -l -w0 2>/dev/null | grep -i -E '"model"|class-code|device-id|connector|IOFBDependent|"name"' | head -20
echo
echo "=== 7. WindowServer's view of the GPU ==="
log show --last 15m --style compact --predicate 'process == "WindowServer"' 2>/dev/null | grep -i -E 'metal|accelerat|GFX0|fb0|framebuffer' | head -15
echo
echo "=== 8. IOAccel classes active? ==="
ioreg -l -w0 2>/dev/null | grep -o -E '"IOAccelContext2"=1|"IOAccelChannel2"=1|"IOAccelDevice"=1|"IOAccelSubmitter2"=1|"IOAccelShared2"=1' | sort | uniq -c
echo "DONE"
