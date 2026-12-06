import plistlib, shutil, datetime, os

# Upstream GPU recipe (1401 app's own WANT_ARGS, Turing settle for TU117)
# + our proven base args. nv_disable=1 is deliberately dropped: it hides the card.
GPU_ARGS = ("-v keepsyms=1 alcid=1 npci=0x2000 gfxrst=4 "
            "nvfb=1 nvaccel=1 nvfbheads=4 -nvkmsnosmooth "
            "amfi_get_out_of_my_way=0x1 amfi=0x80 ipc_control_port_options=0 "
            "nvrmsettle=10000")

CSR = 0x0A43           # upstream / app SIP bits (CSR_ALLOW_UNTRUSTED_KEXTS = 0x01)

MACOS_PATH = (
    "PciRoot(0x0)/Pci(0x1,0x3)/Pci(0x0,0x1)/Sata(0x1,0xFFFF,0x0)/"
    "HD(1,GPT,DF07E8EC-4435-43CC-B9BC-97D89DC45A54,0x28,0x64000)/"
    "VenMedia(BE74FCF7-0B7C-49F3-9147-01F4042E6842,A6D60DDC4C14554EA50BD8AC46B6DCF4)/"
    "\\F9BDB3AC-C66E-4A41-8464-405CFF023881\\System\\Library\\CoreServices\\boot.efi"
)

GUID = "7C436110-AB2A-4BBB-A880-FE41995C9F82"

src = r"C:\Projects\hackintosh-amd\_work\internal"
out = r"C:\Projects\hackintosh-amd\_work\internal-patched"
os.makedirs(out, exist_ok=True)

for tag in ("OC", "BOOT"):
    p = os.path.join(src, tag + "-config.plist")
    d = plistlib.load(open(p, "rb"))

    print("=" * 72)
    print(tag)
    add = d["NVRAM"]["Add"][GUID]
    print("  boot-args old:", add.get("boot-args"))
    print("  csr      old:", add.get("csr-active-config"))
    add["boot-args"] = GPU_ARGS
    add["csr-active-config"] = CSR.to_bytes(4, "little")

    mb = d.setdefault("Misc", {}).setdefault("Boot", {})
    if "Args" in mb:
        print("  Misc.Boot.Args old:", mb["Args"])
    mb["Args"] = GPU_ARGS

    for a in d.get("ACPI", {}).get("Add", []):
        if a.get("Path", "").upper() == "SSDT-HPET.AML" and a.get("Enabled"):
            a["Enabled"] = False
            print("  ACPI: SSDT-HPET.aml -> Enabled=False (uncompiled ASL)")

    entries = mb.setdefault("Entries", [])
    entries = [e for e in entries if e.get("Name") != "macOS 15 (internal SSD)"]
    entries.append({
        "Comment": "Static device path to the macOS 15 Preboot on the internal SSD",
        "Enabled": True,
        "Name": "macOS 15 (internal SSD)",
        "Path": MACOS_PATH,
    })
    mb["Entries"] = entries

    # make sure nothing silently disables logging or boot-path publication
    sec = d.setdefault("Misc", {}).setdefault("Security", {})
    if sec.get("ExposeSensitiveData") != 7:
        print("  ExposeSensitiveData:", sec.get("ExposeSensitiveData"), "-> 7")
        sec["ExposeSensitiveData"] = 7
    dbg = d.setdefault("Misc", {}).setdefault("Debug", {})
    if dbg.get("Target") != 67:
        print("  Debug.Target:", dbg.get("Target"), "-> 67")
        dbg["Target"] = 67

    q = d.get("Kernel", {}).get("Quirks", {})
    print("  ProvideCurrentCpuInfo:", q.get("ProvideCurrentCpuInfo"))
    blocks = [(b.get("Identifier"), b.get("Strategy")) for b in d.get("Kernel", {}).get("Block", []) if b.get("Enabled")]
    print("  Kernel.Block:", blocks)

    dst = os.path.join(out, tag + "-config.plist")
    with open(dst, "wb") as f:
        plistlib.dump(d, f, fmt=plistlib.FMT_XML, sort_keys=True)

    raw = open(dst, "rb").read()
    v = plistlib.load(open(dst, "rb"))
    print("  -> wrote %s (%d bytes, BOM=%s)" % (dst, len(raw), raw[:3] == b"\xef\xbb\xbf"))
    print("  -> verify boot-args:", v["NVRAM"]["Add"][GUID]["boot-args"])
    print("  -> verify csr       : 0x%04X" % int.from_bytes(v["NVRAM"]["Add"][GUID]["csr-active-config"], "little"))
    print("  -> verify entries   :", [(e["Name"], e["Path"][:40] + "...") for e in v["Misc"]["Boot"]["Entries"]])
    print("  -> verify Target    :", v["Misc"]["Debug"]["Target"], "| Expose:", v["Misc"]["Security"]["ExposeSensitiveData"])
