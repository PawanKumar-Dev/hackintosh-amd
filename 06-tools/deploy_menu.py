import os

src = r'C:\Projects\hackintosh-amd\08-offline-installer\macos-menu.sh'
s = open(src, 'r', encoding='utf-8', newline='').read()
s = s.replace('\r\n', '\n')
open(src, 'w', encoding='utf-8', newline='\n').write(s)

b = open(src, 'rb').read()
print('bytes', len(b), '| CR present:', b'\r' in b, '| BOM:', b[:3] == b'\xef\xbb\xbf')
print('first line:', b.split(b'\n')[0].decode())

for dst in (r'D:\menu.sh', r'E:\menu.sh'):
    try:
        with open(dst, 'wb') as f:
            f.write(b)
        print('wrote', dst, os.path.getsize(dst), 'bytes')
    except OSError as e:
        print('SKIP', dst, '-', e.strerror)
