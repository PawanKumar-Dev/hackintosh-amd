import re
from pypdf import PdfReader
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Configuration.pdf"
r = PdfReader(p)
for i, pg in enumerate(r.pages):
    try:
        t = pg.extract_text() or ""
    except Exception:
        continue
    if "Entry Properties" in t or ("Misc.Boot.Entries" in t and "Path" in t):
        print("="*70)
        print("PAGE", i+1)
        print(t[:4000])
