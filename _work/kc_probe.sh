echo "=== 1. which collection holds IONDRVSupport? ==="
for c in /System/Library/KernelCollections/BootKernelExtensions.kc /System/Library/KernelCollections/SystemKernelExtensions.kc /Library/KernelCollections/BootKernelExtensions.kc; do
  [ -f "$c" ] || { echo "-- $c (absent)"; continue; }
  echo "-- $c"
  kmutil inspect --collection-path "$c" 2>/dev/null | grep -i -m3 'IONDRV' || echo "   (kmutil inspect: no IONDRV line / unsupported)"
done
echo
echo "--- kmutil inspect help ---"
kmutil inspect --help 2>&1 | head -20
echo
echo "=== 2. where does the kext physically live? ==="
ls -ld /System/Library/Extensions/IONDRVSupport.kext 2>&1
ls /Library/KernelCollections/ 2>&1
echo
echo "=== 3. is it in the Auxiliary collection too? ==="
kmutil inspect --collection-path /Library/KernelCollections/AuxiliaryKernelExtensions.kc 2>/dev/null | grep -i -m3 'IONDRV' || echo "(not in AuxKC)"
echo
echo "=== 4. Apple's own snapshot state (the 'revert to snapshot' we saw) ==="
diskutil apfs listSnapshots disk1s4 2>&1 | head -20
echo
echo "=== 5. is the Preboot's BootKC writable / what does OpenCore patch? ==="
ls -la /System/Volumes/Preboot/*/System/Library/KernelCollections/ 2>/dev/null | head -20
echo
echo "=== 6. kernel collection actually in use ==="
kmutil showloaded --list-only --bundle-identifier com.apple.iokit.IONDRVSupport 2>&1 | head -5
echo "DONE"
