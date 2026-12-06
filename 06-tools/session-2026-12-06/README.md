# Session diagnostic scripts — 2026-12-06

The scripts that were actually run while chasing the Wi-Fi problem, in the
order they were useful. They are kept verbatim because they document *how*
the answer was found, not just what the answer was.

Most of them are **read-only diagnostics** that were run on the Mac over SSH
with `06-tools/macssh.ps1`; a few change something and say so.

## Reading the machine

| Script | What it answers |
|---|---|
| `mcode-state.sh`, `mcode-state2.sh` | the loaded kexts, the interfaces, the network services, the app's preference domain, the profile store |
| `mcode-root1.sh` | the same, with root: whether `sudo` works over SSH, what changed on disk in the last 45 minutes, the helper's permissions, the IORegistry |
| `mcode-trail.sh` | the app's log around a save attempt, plus the store, the aux file and `/tmp/555.plist` |
| `mcode-full-log.sh` | the app's **complete** startup log, unfiltered — the single most useful file in this folder |
| `mcode-watch.sh` | tails the app's log live for four minutes, for watching a GUI action happen |
| `mcode-post-reboot.sh` | the post-boot verification: GPU, boot-args, the driver-off flag, the link, the OpenCore log |
| `mcode-autoconnect-verify.sh` | the same, focused on proving the automatic re-join |

## Reverse engineering the vendor stack

| Script | What it answers |
|---|---|
| `app-strings.py`, `helper-strings.py` | every printable string in the app and in the helper — this is where the install layout, the profile format and the profile-state names came from |
| `helper-context.py` | the strings **around** the socket/daemon code, with their neighbours — this is how the helper's architecture was reconstructed |
| `unpref-strings.py` | what the third binary (`UnPref`) actually does — it is a *remover*, not a creator |
| `mcode-lsof.sh` | which files and sockets the running app and helper hold |
| `mcode-nested.sh` | the aux directory the app creates, and its contents |

## Testing hypotheses

| Script | The hypothesis it killed or confirmed |
|---|---|
| `mcode-shape-test.sh` | "the store's top-level key is wrong" — four shapes, all identical |
| `mcode-state-test2.sh` | "`profilesState` marks the default profile" — four values, all identical |
| `mcode-key-test.sh` | "the table lives in the app's preference file under another key" |
| `mcode-locate-store.sh` | "the store is in another directory" — eight directories at once |
| `mcode-userpath.sh` | "the store is in the user's own Library" |
| `mcode-nested-shape.sh` | "the table is keyed by SSID **and** BSSID" |
| `mcode-try-state.sh` | "the helper applies the profile when the state says so" (this one restarted only the helper — the wrong process, which is why the next script was needed) |
| `mcode-socket.sh`, `mcode-socket-order.sh` | "the helper needs to start after the app registers its Mach port" |
| `mcode-helper-probe.sh` | "the helper's socket server never starts" — run it by hand with two different umasks |
| `mcode-diff-store.sh` | "the app writes something else than what we hand-made" |
| `mcode-find-store.sh` | "where did the app actually store the profile" — the answer |

## Changing something

| Script | What it changes |
|---|---|
| `mcode-install-wlan.sh` | **installs the vendor stack in its own layout** — the actual fix |
| `mcode-revert-now.sh` | restores the internal SSD's pre-swap config (vendor driver, GPU config untouched) |
| `mcode-prep-revert.sh` | mounts the internal ESP and inspects the backups before touching them |
| `mcode-cleanup.sh`, `mcode-cleanup2.sh` | removes the stray copies and the leftovers, re-signs the bundle |
| `mcode-setup-final.sh`, `mcode-agent-log2.sh`, `mcode-fix-agent.sh` | the LaunchAgent with a user-writable log path |
| `mcode-start-app.sh` | restarts the app through launchd |
| `mcode-socket.sh`, `mcode-helper-probe.sh` | restarts the helper |
| `mcode-last.sh` | parks the old daemon, verifies the picker entries, removes the temporary sudo rule |
| `mcode-final-state.sh` | the end state: symlink, jobs, link, GPU, driver |
| `mcode-fix-sign.sh` | re-signs the app bundle after `cp -R` broke the seal |

## Config patching (Python, run on the Lenovo)

`patch_configs.py`, `patch_internal.py`, `patch_native_wifi.py`,
`patch_scanpolicy.py`, `patch_del.py` — the scripts that produced the
`config.plist` changes (the `NVRAM → Delete` list, the kext list, the
custom picker entry, `ScanPolicy`). `verify_all.py` is the 86-check
verifier described in [../../docs/06-tools-reference.md](../../docs/06-tools-reference.md).
