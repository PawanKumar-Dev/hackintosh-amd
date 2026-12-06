import re

def strings(path, minlen=3):
    data = open(path, 'rb').read()
    out, cur = [], bytearray()
    for b in data:
        if 32 <= b < 127:
            cur.append(b)
        else:
            if len(cur) >= minlen:
                out.append(cur.decode('ascii'))
            cur = bytearray()
    if len(cur) >= minlen:
        out.append(cur.decode('ascii'))
    return out

p = r"C:\Projects\hackintosh-amd\05-wifi\StatusBarApp\RtWlanHelper"
s = strings(p)

# print the neighbourhood of every socket / daemon / port related string
keys = ['DAEMON_SOCK', 'daemon.socket', 'startSocketServer', 'CFMessagePort',
        'cfport', 'getSocketDataWithName', 'SendCommand', 'CmdTask', 'PollWlanClass',
        'FindAndLink', 'DriverServiceOpen', 'initWifiProfiles', 'getDefaultProfileName',
        'storeWiFiProfile', 'setApplyProfileInfo', 'WirelessAssociate']
hits = []
for i, x in enumerate(s):
    if any(k.lower() in x.lower() for k in keys):
        hits.append(i)

shown = set()
for h in hits:
    lo, hi = max(0, h - 6), min(len(s), h + 7)
    if any(i in shown for i in range(lo, hi)):
        continue
    print("--- around index %d ---" % h)
    for i in range(lo, hi):
        print("  %4d  %s" % (i, s[i]))
        shown.add(i)
    print()
