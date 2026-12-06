from pypdf import PdfReader
p = r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Configuration.pdf"
r = PdfReader(p)
for i in (55, 56):
    t = r.pages[i].extract_text() or ""
    print("="*70)
    print("PAGE", i+1)
    print(t[:3500])
