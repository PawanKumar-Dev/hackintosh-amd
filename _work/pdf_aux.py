from pypdf import PdfReader
import re
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Configuration.pdf"
r = PdfReader(p)
for i, pg in enumerate(r.pages):
    t = pg.extract_text() or ""
    if "HideAuxiliary" in t:
        print("="*70); print("PAGE", i+1)
        for m in re.finditer(r"HideAuxiliary", t):
            s = max(0, m.start()-900)
            print(t[s:m.start()+1200])
            print("-"*40)
