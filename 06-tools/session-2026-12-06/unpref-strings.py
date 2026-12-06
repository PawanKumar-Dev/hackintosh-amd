import re, os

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

p = r"C:\Projects\hackintosh-amd\05-wifi\StatusBarApp\StatusBarApp.app\Contents\MacOS\UnPref"
print("size:", os.path.getsize(p))
s = strings(p)
print("strings:", len(s))
for x in s:
    if len(x) > 2:
        print("  " + x)
