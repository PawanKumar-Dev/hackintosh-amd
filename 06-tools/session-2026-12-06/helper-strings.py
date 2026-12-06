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
print("helper strings:", len(s))

def show(title, pred, limit=50):
    print("\n=== " + title + " ===")
    seen, n = set(), 0
    for x in s:
        if pred(x) and x not in seen:
            seen.add(x); print("  " + x); n += 1
            if n >= limit: break

show("cmd / task handling", lambda x: re.search(r'(?i)(cmdtask|argv|argc|usage|task|command)', x))
show("profile state values", lambda x: re.search(r'(?i)(profilesstate|valid|default|first_time_to_link|setdefaultprofilestate)', x))
show("connect / apply", lambda x: re.search(r'(?i)(applyprofile|setapplyprofile|connect|associate|assoc)', x))
show("plist / store paths", lambda x: re.search(r'(?i)(\.plist|profile1x|wlan)', x))
show("objective-c classes", lambda x: re.search(r'(?i)^[+-]\[|_\$OBJC_CLASS', x), limit=40)
