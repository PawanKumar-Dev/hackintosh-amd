from pypdf import PdfReader
import re
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Configuration.pdf"
r = PdfReader(p)
for i, pg in enumerate(r.pages):
    t = pg.extract_text() or ""
    if "ScanPolicy" in t:
        print("="*70); print("PAGE", i+1)
        # print the ScanPolicy paragraph with context
        idx = t.find("ScanPolicy")
        print(t[max(0,idx-200):idx+1800])
        print()
