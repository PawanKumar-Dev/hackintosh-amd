import plistlib
d = plistlib.load(open(r"C:\Projects\hackintosh-amd\01-bootloader\OpenCore-1.0.8-RELEASE\Docs\Sample.plist","rb"))
print("Tools entry keys:", sorted(d["Tools"][0].keys()))
print("Tools[0] sample:", {k:v for k,v in d["Tools"][0].items() if k in ("Arch","Name","Path","Enabled","RealPath")})
print("NVRAM Delete schema keys:", list(d["NVRAM"]["Delete"].keys()))
