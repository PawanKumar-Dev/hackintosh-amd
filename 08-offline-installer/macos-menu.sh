#!/bin/bash
# =====================================================================
#  macos-menu.sh  --  helper menu for the macOS Sequoia recovery
#  Run with:   bash /Volumes/EFI/menu.sh
#  Every action is a numbered choice - nothing to type.
# =====================================================================

# The Wi-Fi credentials are NOT hard-coded here. Put them in a file called
# "wifi-credentials.txt" next to this script (see
# wifi-credentials.txt.example) - it is read here, and it is git-ignored.
# Format:  Network = <ssid>      Password = <password>
CRED_FILE="$(dirname "$0")/wifi-credentials.txt"
if [ -f "$CRED_FILE" ]; then
  WIFI_SSID=$(sed -n 's/^[[:space:]]*Network[[:space:]]*[:=][[:space:]]*//p' "$CRED_FILE" | head -1)
  WIFI_PASS=$(sed -n 's/^[[:space:]]*Password[[:space:]]*[:=][[:space:]]*//p' "$CRED_FILE" | head -1)
else
  WIFI_SSID=""
  WIFI_PASS=""
fi

say()  { printf '  %s\n' "$*"; }
ok()   { printf '  [ok] %s\n' "$*"; }
warn() { printf '  [!!] %s\n' "$*"; }
err()  { printf '  [ERROR] %s\n' "$*"; }
head2(){ printf '\n=== %s ===\n' "$*"; }
pause(){ printf '\n  press Enter for the menu... '; read -r _ || true; }

# ---------------------------------------------------------------- helpers --
ext_dev()  { diskutil list external 2>/dev/null | sed -n 's|^/dev/disk\([0-9]*\).*|/dev/disk\1|p' | sed -n '1p'; }
int_dev()  { diskutil list internal 2>/dev/null | sed -n 's|^/dev/disk\([0-9]*\).*|/dev/disk\1|p' | sed -n '1p'; }

find_slice() {
  local n
  n=$(diskutil list "$1" 2>/dev/null | sed -n 's|^/dev/disk\([0-9]*\).*|\1|p' | sed -n '1p')
  [ -z "$n" ] && return 1
  diskutil list "$1" 2>/dev/null | sed -n "s|^ *\([0-9]\+\):.*$2.*|/dev/disk${n}s\1|p" | sed -n '1p'
}

apfs_vol() { diskutil apfs list 2>/dev/null | sed -n 's|.*APFS Volume \(disk[0-9]*s[0-9]*\) (\([^)]*\)).*|\1 \2|p'; }
vol_by_name() { apfs_vol | awk -v n="$1" '$2==n {print $1; exit}'; }
vol_name_of()  { apfs_vol | awk -v d="$1" '$1==d {print $2; exit}'; }

# the internal APFS volume, whatever it is called
int_vol() {
  local v
  v=$(vol_by_name "Macintosh HD"); [ -z "$v" ] && v=$(vol_by_name "GPT")
  [ -z "$v" ] && v=$(apfs_vol | awk '$2!="Preboot" && $2!="Recovery" && $2!="VM" {print $1; exit}')
  echo "$v"
}

unplug_vol() {
  for v in /Volumes/*; do
    [ -f "$v/UnPlugged.command" ] && { echo "$v"; return; }
  done
}

net_tools() {
  for t in networksetup airport ipconfig; do
    command -v $t >/dev/null 2>&1 && echo "$t"
  done
}

# ------------------------------------------------------------------ actions --
a_status() {
  head2 "STATUS"
  say "Volumes:"; ls -1 /Volumes 2>/dev/null | sed 's/^/    /'
  say ""; say "Space:"; df -h 2>/dev/null | sed 's/^/    /'
  say ""; say "APFS volumes:"; apfs_vol | sed 's/^/    /'
  say ""; say "Disks:"
  diskutil list 2>/dev/null | sed -n 's|^/dev/disk\([0-9]*\) (\(.*\)):|    disk\1  \2|p' | sed -n '1,20p'
}

a_mount_ext() {
  head2 "MOUNT THE EXTERNAL DRIVE"
  local esp data
  esp=$(find_slice external "EFI")
  data=$(find_slice external "exFAT")
  if [ -n "$esp" ];  then diskutil mount "$esp"  && ok "ESP ($esp)";  else err "no FAT32 ESP found"; fi
  if [ -n "$data" ]; then diskutil mount "$data" && ok "data ($data)"; else err "no exFAT volume found"; fi
  say ""; ls -1 /Volumes 2>/dev/null | sed 's/^/    /'
}

a_wifi() {
  head2 "CONNECT TO WI-FI"
  local t
  say "network interfaces present:"
  ifconfig -l 2>/dev/null | sed 's/^/    /'
  say ""
  say "Realtek drivers loaded in this recovery:"
  kextstat 2>/dev/null | grep -iE "rtwlan|realtek" | sed 's/^/    /'
  if ! kextstat 2>/dev/null | grep -qiE "rtwlan|realtek"; then
    warn "no Realtek kext loaded - the dongle will NOT work here"
    warn "(the recovery did not pick up com.apple.recovery.boot\\Kexts)"
  fi
  say ""
  t=$(net_tools)
  if [ -z "$t" ]; then
    err "this recovery has NO network tools (no networksetup / airport)"
    warn "WiFi cannot be used here. Use the offline install (option 6)."
    return
  fi
  say "available: $t"
  networksetup -listallhardwareports 2>/dev/null | sed 's/^/    /'
  say ""
  say "trying en0 then en1..."
  networksetup -setairportnetwork en0 "$WIFI_SSID" "$WIFI_PASS" 2>&1 | sed 's/^/    /'
  networksetup -setairportnetwork en1 "$WIFI_SSID" "$WIFI_PASS" 2>&1 | sed 's/^/    /'
  say ""; a_net
}

a_net() {
  head2 "INTERNET CHECK"
  say "IPv4:"; ifconfig 2>/dev/null | grep 'inet ' | sed 's/^/    /'
  say ""; say "Ping:"; ping -c 3 -t 8 apple.com 2>&1 | sed 's/^/    /'
}

a_shared() {
  head2 "MOUNT THE STAGED BaseSystem.dmg AS \"Shared Support\""
  local v img
  v=$(int_vol); img=""
  [ -n "$v" ] && [ -f "$v/macOS Install Data/BaseSystem.dmg" ] && img="$v/macOS Install Data/BaseSystem.dmg"
  if [ -z "$img" ]; then err "no staged BaseSystem.dmg found"; return; fi
  ok "found: $img"
  hdiutil detach "/Volumes/Shared Support" >/dev/null 2>&1
  hdiutil attach -mountpoint "/Volumes/Shared Support" "$img" 2>&1 | sed 's/^/    /'
  say ""; ls -1 "/Volumes/Shared Support" 2>/dev/null | sed 's/^/    /'
}

a_unplugged() {
  head2 "INSTALL OFFLINE (UnPlugged)"
  local v
  v=$(unplug_vol)
  if [ -z "$v" ]; then
    err "UnPlugged.command not found - run option 2 first (mount the external drive)"
    return
  fi
  ok "found $v/UnPlugged.command"
  cat <<'EOS'

  When it asks:
     approach       -> 1   (Fully expand InstallAssistant.pkg)
     target volume  -> Macintosh HD   (the internal 240 GB SSD)
     continue?      -> y

EOS
  pause
  bash "$v/UnPlugged.command"
}

a_rename() {
  head2 "RENAME THE INTERNAL VOLUME TO \"Macintosh HD\""
  local v name
  v=$(int_vol)
  if [ -z "$v" ]; then err "internal APFS volume not found"; return; fi
  name=$(vol_name_of "$v")
  say "internal volume: $v  ($name)"
  if [ "$name" = "Macintosh HD" ]; then ok "already named Macintosh HD"; return; fi
  diskutil rename "$v" "Macintosh HD" && ok "renamed"
}

a_erase() {
  head2 "ERASE THE INTERNAL SSD  (DESTRUCTIVE)"
  local d
  d=$(int_dev)
  if [ -z "$d" ]; then err "no internal disk found"; return; fi
  say "about to erase: $d"
  warn "This deletes EVERYTHING on the internal drive."
  read -r -p "  Type YES to continue: " a
  if [ "$a" = "YES" ]; then diskutil eraseDisk APFS GPT "$d" && ok "erased, APFS/GPT"
  else say "cancelled"; fi
}

a_efi_to_internal() {
  head2 "COPY OPENCORE EFI TO THE INTERNAL ESP"
  local esp extesp
  esp=$(find_slice internal "EFI")
  extesp=$(find_slice external "EFI")
  if [ -z "$esp" ]; then err "internal ESP not found"; return; fi
  if [ -z "$extesp" ]; then err "external ESP not found - run option 2 first"; return; fi
  diskutil mount "$extesp" -mountPoint /mnt/esp 2>&1 | sed 's/^/    /'
  mkdir -p /mnt/intelfi
  diskutil mount "$esp" -mountPoint /mnt/intelfi 2>&1 | sed 's/^/    /'
  say "copying OpenCore from the external ESP to the internal ESP..."
  cp -R /mnt/esp/EFI /mnt/intelfi/ 2>&1 | sed 's/^/    /'
  say ""; say "internal ESP now contains:"
  ls -1 /mnt/intelfi 2>/dev/null | sed 's/^/    /'
  ls -1 /mnt/intelfi/EFI 2>/dev/null | sed 's/^/    /'
  diskutil unmount /mnt/esp >/dev/null 2>&1
  diskutil unmount /mnt/intelfi >/dev/null 2>&1
}

a_loader_internal() {
  head2 "COPY THE STAGED LOADER TO THE INTERNAL ESP"
  local esp v src
  esp=$(find_slice internal "EFI")
  if [ -z "$esp" ]; then err "internal ESP not found"; return; fi
  v=$(int_vol)
  src=""
  [ -n "$v" ] && [ -d "$v/macOS Install Data/Locked Files/Boot Files" ] && src="$v/macOS Install Data/Locked Files/Boot Files"
  if [ -z "$src" ]; then err "staged Boot Files folder not found (no staged install?)"; return; fi
  say "source: $src"
  mkdir -p /mnt/intelfi
  diskutil mount "$esp" -mountPoint /mnt/intelfi 2>&1 | sed 's/^/    /'
  mkdir -p "/mnt/intelfi/com.apple.recovery.boot"
  cp -R "$src/." "/mnt/intelfi/com.apple.recovery.boot/" 2>&1 | sed 's/^/    /'
  say ""; say "internal ESP recovery folder now contains:"
  ls -1 "/mnt/intelfi/com.apple.recovery.boot" 2>/dev/null | sed 's/^/    /'
  say ""
  warn "now set the BIOS to boot the INTERNAL SSD first, then reboot"
  diskutil unmount /mnt/intelfi >/dev/null 2>&1
}

a_loader_external() {
  head2 "COPY THE STAGED LOADER TO THE EXTERNAL ESP"
  local extesp v src
  extesp=$(find_slice external "EFI")
  if [ -z "$extesp" ]; then err "external ESP not found - run option 2 first"; return; fi
  v=$(int_vol)
  src=""
  [ -n "$v" ] && [ -d "$v/macOS Install Data/Locked Files/Boot Files" ] && src="$v/macOS Install Data/Locked Files/Boot Files"
  if [ -z "$src" ]; then err "staged Boot Files folder not found (no staged install?)"; return; fi
  say "source: $src"
  diskutil mount "$extesp" -mountPoint /mnt/esp 2>&1 | sed 's/^/    /'
  mkdir -p "/mnt/esp/com.apple.recovery.boot"
  cp -R "$src/." "/mnt/esp/com.apple.recovery.boot/" 2>&1 | sed 's/^/    /'
  say ""; ls -1 "/mnt/esp/com.apple.recovery.boot" 2>/dev/null | sed 's/^/    /'
  diskutil unmount /mnt/esp >/dev/null 2>&1
}

a_preboot() {
  head2 "MOUNT THE INTERNAL PREBOOT + SHOW THE STAGED INSTALLER"
  local p
  p=$(vol_by_name "Preboot")
  if [ -z "$p" ]; then err "Preboot volume not found"; return; fi
  diskutil mount "$p" 2>&1 | sed 's/^/    /'
  say ""; ls -1 /Volumes/Preboot 2>/dev/null | sed 's/^/    /'
  for d in /Volumes/Preboot/*/; do
    say "contents of $d"; ls -1 "$d" 2>/dev/null | sed 's/^/    /'
  done
  say ""; say "boot.efi files found:"
  ls -1 /Volumes/Preboot/*/*/boot.efi /Volumes/Preboot/*/boot.efi 2>/dev/null | sed 's/^/    /'
}

a_config() {
  head2 "SHOW THE OPENCORE CONFIG VALUES"
  local extesp
  extesp=$(find_slice external "EFI")
  if [ -z "$extesp" ]; then err "external ESP not found - run option 2 first"; return; fi
  diskutil mount "$extesp" -mountPoint /mnt/esp >/dev/null 2>&1
  plutil -p /mnt/esp/EFI/OC/config.plist 2>/dev/null \
    | grep -E 'ActivateHpetSupport|DummyPowerManagement|ProvideCurrentCpuInfo|SetupVirtualMap|DevirtualiseMmio|DisableVariableWrite|HideAuxiliary|"Timeout"|SystemProductName' \
    | sed 's/^/    /'
  diskutil unmount /mnt/esp >/dev/null 2>&1
}

a_help() {
  head2 "RAW COMMANDS (reference only)"
  cat <<'EOS'
    networksetup -setairportnetwork en0 "<your SSID>" "<your password>"
    ifconfig | grep "inet "
    ping -c 3 apple.com
    ls /Volumes
    bash /Volumes/UNPLUGGED/UnPlugged.command
    ls -la "/Volumes/Macintosh HD/macOS Install Data/"
    diskutil list
    reboot
EOS
}

a_reboot() {
  head2 "REBOOT"
  read -r -p "  Reboot now? (y/N) " a
  [ "$a" = "y" ] && reboot
}

# -------------------------------------------------------------------- menu --
banner() {
  printf '\n'
  printf '==================================================\n'
  printf '  macOS Sequoia install helper\n'
  printf '  recovery 15.x  |  SMBIOS MacPro7,1  |  csr 0xA77\n'
  printf '==================================================\n'
}

menu() {
  banner
  cat <<'EOS'
   1) Status: volumes, disks, space
   2) Mount the external drive (EFI + UNPLUGGED)
   3) Connect to Wi-Fi
   4) Check the internet
   5) Mount the staged BaseSystem.dmg as "Shared Support"
   6) Install OFFLINE  (UnPlugged)
   7) Rename the internal volume to "Macintosh HD"
   8) Erase the internal SSD  (DESTRUCTIVE)
   9) Copy OpenCore EFI to the internal ESP
  10) Copy the staged loader to the INTERNAL ESP
  11) Copy the staged loader to the EXTERNAL ESP
  12) Mount internal Preboot + show staged installer
  13) Show OpenCore config values
  14) Show the raw commands (reference)
  15) Reboot
   0) Quit
EOS
}

while true; do
  menu
  printf '\n  Choose: '
  read -r c || break
  c=$(printf '%s' "$c" | tr -d '\r')
  case "$c" in
    1)  a_status ;;
    2)  a_mount_ext ;;
    3)  a_wifi ;;
    4)  a_net ;;
    5)  a_shared ;;
    6)  a_unplugged ;;
    7)  a_rename ;;
    8)  a_erase ;;
    9)  a_efi_to_internal ;;
    10) a_loader_internal ;;
    11) a_loader_external ;;
    12) a_preboot ;;
    13) a_config ;;
    14) a_help ;;
    15) a_reboot ;;
    0)  printf '\n  Bye.\n'; exit 0 ;;
    "") ;;
    *)  warn "unknown choice: $c" ;;
  esac
  [ "$c" != "6" ] && pause
done
