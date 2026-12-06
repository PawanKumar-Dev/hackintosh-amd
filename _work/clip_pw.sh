set -u
F=/Users/pk/mcode-kit/wifi-connect.txt
echo "=== the file, with the secret redacted, to confirm the format ==="
sed -E 's/^([[:space:]]*(Network|Password)[^:]*:).*/\1 <REDACTED>/I' "$F" | head -8
echo
echo "=== extract the password into the GUI session's pasteboard (no printing) ==="
launchctl asuser 501 sh -c "sed -nE 's/^[[:space:]]*[Pp]assword[[:space:]]*:[[:space:]]*(.+)\$/\1/p' '$F' | head -1 | tr -d '\r' | pbcopy"
echo "  pasteboard length now: $(launchctl asuser 501 sh -c 'pbpaste | wc -c' | tr -d ' ')"
echo "  (the value itself is never printed)"
echo
echo "=== confirm the GUI session owns that pasteboard ==="
launchctl asuser 501 sh -c 'pbpaste | wc -c | tr -d " " | sed "s/^/  bytes: /"'
echo
echo "=== the file the app will read is unchanged ==="
stat -f '%Sp %Su:%Sg %z bytes  %N' "$F"
