import re
from pypdf import PdfReader
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Configuration.pdf"
r = PdfReader(p)
print("pages:", len(r.pages))
hits = []
for i, pg in enumerate(r.pages):
    try:
        t = pg.extract_text() or ""
    except Exception:
        t = ""
    if re.search(r"Entries", t) and re.search(r"Misc", t):
        hits.append((i, t))
for i, t in hits[:4]:
    print("="*70)
    print("PAGE", i+1)
    print(t[:3000])
