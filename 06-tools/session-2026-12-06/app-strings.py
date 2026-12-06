import re, sys, collections

def strings(path, minlen=4):
    data = open(path, 'rb').read()
    out = []
    cur = bytearray()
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

path = r"C:\Projects\hackintosh-amd\05-wifi\StatusBarApp\StatusBarApp.app\Contents\MacOS\StatusBarApp"
s = strings(path)
print("total strings:", len(s))

def show(title, pred, limit=60):
    print("\n=== " + title + " ===")
    seen = set()
    n = 0
    for x in s:
        if pred(x) and x not in seen:
            seen.add(x)
            print("  " + x)
            n += 1
            if n >= limit:
                break

show("profile / default-profile identifiers",
     lambda x: re.search(r'(?i)(defaultprofile|currentdefault|profileslist|wifiprofiles|realtekprofiles|profilesstate|profiletable|first_time_to_link)', x))
show("apply / connect / watchdog",
     lambda x: re.search(r'(?i)(applytheprofile|watchdog|trytoconnect|reconnect|applyprofile|setprofile)', x))
show("plist file names",
     lambda x: re.search(r'(?i)\.plist', x) and len(x) < 90)
show("pref / userdefault keys",
     lambda x: re.search(r'(?i)(NSUserDefaults|standardUserDefaults|objectForKey|setObject:forKey|CFPreferences)', x))
show("wifi Utility / network keys",
     lambda x: re.search(r'(?i)(wifiutility|networksetup|airport|preferred|knownnetwork)', x))
