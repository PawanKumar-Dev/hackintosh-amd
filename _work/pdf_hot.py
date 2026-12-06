from pypdf import PdfReader
import re
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Configuration.pdf"
r = PdfReader(p)
for i, pg in enumerate(r.pages):
    t = pg.extract_text() or ""
    if re.search(r"Hotkey", t) and re.search(r"ESC|Esc", t):
        print("="*70); print("PAGE", i+1)
        idx = t.find("Hotkey")
        print(t[max(0,idx-600):idx+2200])
        break
