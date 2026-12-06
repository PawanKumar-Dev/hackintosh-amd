from pypdf import PdfReader
import re
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Configuration.pdf"
r = PdfReader(p)
# Kernel section pages ~28-41
for i in range(27, 42):
    t = r.pages[i].extract_text() or ""
    if re.search(r'Block Properties|collection|Auxiliary|patch', t, re.I):
        print("="*70); print("PAGE", i+1); print(t[:3800])
