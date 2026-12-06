echo "=== A. who owns NVRMBootFB / GFX0 ==="
ioreg -c NVRMBootFB -l -w0 2>/dev/null | head -40
echo
echo "--- GFX0 (the NVIDIA card) properties ---"
ioreg -r -n GFX0 -l -w0 2>/dev/null | head -60
echo
echo "=== B. is the framebuffer the NVIDIA one or the generic one? ==="
ioreg -l -w0 2>/dev/null | grep -i -E 'IOFBDependent|AppleDisplay|"IOPCFB"|model"|IONDRV' | head -25
echo
echo "=== C. kext presence in every collection ==="
kextstat -l 2>/dev/null | grep -i -E 'nvrm|nvaccel|nvidia' || echo "(kextstat -l: none)"
kmutil showloaded --list-only 2>/dev/null | grep -i -E 'nvrm|nvaccel|nvidia' || echo "(kmutil: none)"
ls -la /Library/KernelCollections/AuxiliaryKernelExtensions.kc 2>&1
echo "--- driver's own kext copies ---"
ls -la /Library/NullMoth/kexts 2>&1
echo
echo "=== D. driver sysctls (the guard's state) ==="
sysctl -a 2>/dev/null | grep -i -E 'nvrm|nvidia|nullmoth' | head -20 || echo "(none)"
echo
echo "=== E. WindowServer / GPU errors this boot ==="
log show --last 12m --style compact --predicate 'process == "WindowServer"' 2>/dev/null | grep -i -E 'metal|gpu|nvidia|nvrm|display|framebuffer' | head -25
echo
echo "=== F. all kernel messages mentioning nvrm/nvidia/Metal ==="
log show --last 12m --style compact --predicate 'process == "kernel"' 2>/dev/null | grep -i -E 'nvrm|nvidia|metal|agdc|fb' | head -25
echo
echo "=== G. the nvmtl plugin the driver ships ==="
ls -la /Library/GPUBundles/nvmtl/ 2>&1 | head -20
echo "--- allow file ---"
cat /Library/GPUBundles/nvmtl-allow.txt 2>&1
echo
echo "=== H. did the driver publish anything to the unified log (its own subsystem)? ==="
log show --last 12m --style compact 2>/dev/null | grep -i -E 'NullMoth|nvidia-macos|gsp' | head -20
echo
echo "=== I. connectors on the card ==="
ioreg -r -n GFX0 -l -w0 2>/dev/null | grep -i -E 'connector|display|status|DP|HDMI|DVI' | head -20
echo
echo "=== J. AppleGraphicsDeviceControl / AGPM ==="
ioreg -l -w0 2>/dev/null | grep -i -E 'AGPM|AppleGraphicsDeviceControl' | head -10
echo "DONE"
