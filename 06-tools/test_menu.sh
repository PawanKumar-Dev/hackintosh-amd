#!/bin/bash
# quick self-test for macos-menu.sh
printf '0\n' > /tmp/in0.txt
printf '3\r\n' > /tmp/in3.txt
printf 'q\n' > /tmp/inq.txt

echo "--- test 1: input '0' should print Bye and exit ---"
bash /c/Projects/hackintosh-amd/08-offline-installer/macos-menu.sh < /tmp/in0.txt 2>&1 | grep -E "Bye|unknown" | head -3
echo "exit=$?"

echo "--- test 2: input '3\\r' (CRLF) should reach the wifi branch, not 'unknown' ---"
bash /c/Projects/hackintosh-amd/08-offline-installer/macos-menu.sh < /tmp/in3.txt 2>&1 | grep -E "unknown choice|CONNECT TO WI-FI" | head -3
echo "exit=$?"

echo "--- test 3: helper functions exist ---"
bash -c 'source /dev/stdin <<EOF
$(sed -n "/^# ---------------------------------------------------------------- helpers --/,/^net_tools()/p" /c/Projects/hackintosh-amd/08-offline-installer/macos-menu.sh)
EOF
echo "apfs_vol ran, output:"; apfs_vol | head -3; echo "int_vol:"; int_vol; echo "(empty here is expected - no macOS)"'
