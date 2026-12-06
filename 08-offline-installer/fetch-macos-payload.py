#!/usr/bin/env python3
"""
fetch-macos-payload.py -- download the macOS installer payload from Apple's
own CDN, with nothing but the Python standard library.

Why this exists: the bundled gibMacOS fetches with `requests`, which is not
installed on a plain Python 3 (and is one more thing to go wrong on the Ryzen
PC). This script does the same job with urllib, resumes an interrupted
download instead of starting over, and verifies the byte count of every file
against the server's Content-Length.

    python fetch-macos-payload.py <target folder>

It fetches the files for macOS Sequoia 15.8.3 (build 24H241) - the same
product gibMacOS picks with "-v 15 -c publicrelease".

Those files are what UnPlugged expands into the full "Install macOS Sequoia.app",
which is what lets the install run with no network at all.
"""

import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

PRODUCT = "142-54123"
BASE = ("https://swcdn.apple.com/content/downloads/35/30/"
        "142-54123-A_L1FDSOKH17/4v632s6ip8ranyhu7hc09akv6d5239x9tq/")

FILES = [
    "InstallAssistant.pkg",
    "InstallInfo.plist",
    "MajorOSInfo.pkg",
    "UpdateBrain.zip",
    "com_apple_MobileAsset_MacSoftwareUpdate.plist",
]

UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"


def human(n):
    if n is None:
        return "?"
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return "%.1f %s" % (n, unit)
        n /= 1024.0
    return "%.1f GB" % n


def head(url):
    """Content-Length of a URL, or None."""
    req = urllib.request.Request(url, method="HEAD", headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            length = r.headers.get("Content-Length")
            return int(length) if length else None
    except Exception:
        return None


def refresh_urls():
    """Ask the bundled gibMacOS where the files live now (Apple rotates them)."""
    gib = Path(__file__).resolve().parent.parent / "06-tools" / "gibMacOS-master"
    script = gib / "gibMacOS.py"
    if not script.is_file():
        return None
    try:
        out = subprocess.run([sys.executable, str(script), "-i", "-v", "15",
                              "-c", "publicrelease"],
                             capture_output=True, text=True, timeout=180)
    except Exception:
        return None
    urls = {}
    current = None
    for line in (out.stdout or "").splitlines():
        if " --> " in line:
            url = line.split(" --> ", 1)[1].strip()
            if url.startswith("http"):
                current = url.rsplit("/", 1)[1]
                urls[current] = url
    return urls or None


def download(url, dest, expected=None, attempts=40):
    """Download with resume. Returns True only when the file is complete.

    A connection that dies mid-stream raises no exception - the server just
    closes the socket and the read loop ends. Treating that as success is how
    you end up with a "downloaded" file that is half the size it should be, so
    the size is checked against Content-Length after every pass and the
    download is resumed until it matches.
    """
    dest = Path(dest)
    part = dest.with_suffix(dest.suffix + ".part")

    for attempt in range(1, attempts + 1):
        have = part.stat().st_size if part.exists() else 0
        if expected and have >= expected:
            os.replace(str(part), str(dest))
            print("    done: %s (%s)" % (dest.name, human(dest.stat().st_size)), flush=True)
            return True

        headers = {"User-Agent": UA}
        if have:
            headers["Range"] = "bytes=%d-" % have
        try:
            req = urllib.request.Request(url, headers=headers)
            with urllib.request.urlopen(req, timeout=120) as r:
                length = r.headers.get("Content-Length")
                length = int(length) if length else None
                if r.status == 206:
                    mode = "ab"
                    total = (length + have) if length else expected
                else:
                    mode = "wb"          # server ignored the Range header
                    have = 0
                    total = length if length else expected
                with open(str(part), mode) as f:
                    last = time.time()
                    last_bytes = have
                    while True:
                        chunk = r.read(1 << 20)
                        if not chunk:
                            break
                        f.write(chunk)
                        have += len(chunk)
                        now = time.time()
                        if now - last >= 5:
                            speed = (have - last_bytes) / (now - last) / (1 << 20)
                            pct = ("%.1f%%" % (100.0 * have / total)) if total else "?"
                            print("    %s  %s / %s  at %.1f MB/s"
                                  % (pct, human(have), human(total), speed), flush=True)
                            last, last_bytes = now, have
                    f.flush()
                    os.fsync(f.fileno())

            got = part.stat().st_size
            if expected and got < expected:
                print("    connection ended early at %s of %s - resuming"
                      % (human(got), human(expected)), flush=True)
                time.sleep(3)
                continue
            if expected and got > expected:
                print("    got more than expected (%s > %s) - starting this file over"
                      % (human(got), human(expected)), flush=True)
                part.unlink()
                continue
            os.replace(str(part), str(dest))
            print("    done: %s (%s)" % (dest.name, human(dest.stat().st_size)), flush=True)
            return True
        except urllib.error.HTTPError as exc:
            if exc.code == 416 and part.exists():
                os.replace(str(part), str(dest))
                print("    done: %s (already complete)" % dest.name, flush=True)
                return True
            print("    attempt %d failed: %s" % (attempt, exc), flush=True)
            time.sleep(min(30, 5 * attempt))
        except Exception as exc:
            print("    attempt %d failed: %s" % (attempt, exc), flush=True)
            time.sleep(min(30, 5 * attempt))
    return False


def main():
    if len(sys.argv) < 2:
        print(__doc__)
        return 2
    target = Path(sys.argv[1])
    target.mkdir(parents=True, exist_ok=True)

    print("macOS payload target: %s" % target, flush=True)
    print("Product: macOS Sequoia 15.8.3 (24H241)", flush=True)
    print("", flush=True)

    urls = {name: BASE + name for name in FILES}
    refreshed = refresh_urls()
    if refreshed:
        for name, url in refreshed.items():
            if name in urls:
                urls[name] = url
        print("  (URLs refreshed from Apple's current catalog)", flush=True)

    print("", flush=True)
    failures = []
    for name in FILES:
        url = urls.get(name) or (BASE + name)
        dest = target / name
        total = head(url)
        if dest.exists():
            size = dest.stat().st_size
            if total and size == total:
                print("  %s is already here (%s) - skipping" % (name, human(size)), flush=True)
                continue
            print("  %s is incomplete (%s of %s) - re-downloading" %
                  (name, human(size), human(total)), flush=True)
            dest.unlink()
        print("  %s  (%s)" % (name, human(total)), flush=True)
        if not download(url, dest, expected=total):
            failures.append(name)
        print("", flush=True)

    if failures:
        print("FAILED: %s" % ", ".join(failures), flush=True)
        print("Run this again - it resumes where it stopped.", flush=True)
        return 1

    print("All payload files are on the drive.", flush=True)
    print("UnPlugged will find them on the UNPLUGGED volume.", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
