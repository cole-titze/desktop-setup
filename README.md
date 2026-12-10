# desktop-setup

Bootstrap scripts for a fresh desktop install. Three setups are available:

| Setup | Folder | OS |
|-------|--------|----|
| Kubuntu | `kubuntu/` | Kubuntu 24.04 LTS — full desktop (KDE, Steam, Sunshine, Docker, Minecraft) |
| Bazzite | `bazzite/` | Bazzite — dev tools + Minecraft only (Steam/gaming is pre-installed on Bazzite) |
| macOS | `macos/` | MacBook as a Sunshine host, with Screen Sharing for the lock screen |

---

## Kubuntu

### Standard route

#### 1. Install the OS
[Download Kubuntu 24.04 LTS](https://kubuntu.org/getkubuntu/) and do a clean install.

#### 2. Clone and run
```bash
sudo apt-get update && sudo apt-get install -y git
git clone https://github.com/cole-titze/desktop-setup.git
cd desktop-setup
bash kubuntu/setup.sh
```

#### 3. Add SSH key to GitHub
The setup generates `~/.ssh/id_ed25519` and prints the public key. Add it at:
https://github.com/settings/ssh/new

### Agent route

#### 1. Install the OS and bootstrap Node + Claude Code
```bash
sudo apt-get update && sudo apt-get install -y git curl
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
source ~/.nvm/nvm.sh
nvm install --lts
curl -fsSL https://claude.ai/install.sh | bash
```

#### 2. Clone the repo and let Claude run the setup
```bash
git clone https://github.com/cole-titze/desktop-setup.git
cd desktop-setup
claude "Run bash kubuntu/setup.sh -y to fully set up this Kubuntu machine"
```

#### 3. Add SSH key to GitHub
Claude will print the public key during the SSH step. Add it at:
https://github.com/settings/ssh/new

### Manual steps (both routes)
- Add DHCP reservation in Pi-hole for a static IP
- Enable auto-login in KDE System Settings > Users (for Steam console experience)
- Copy Minecraft world backups to `/opt/bedrock/data/worlds`
- Set monitor refresh rate to max
- Connect Moonlight to `https://localhost:47990` for initial Sunshine pairing

---

## Bazzite

### Standard route

#### 1. Install the OS
[Download Bazzite](https://bazzite.gg/) and do a clean install.

#### 2. Clone and run
```bash
git clone https://github.com/cole-titze/desktop-setup.git
cd desktop-setup
bash bazzite/setup.sh
```

#### 3. Reboot
The PostgreSQL client and CLI tools are installed via `rpm-ostree` and require a reboot to activate. Everything else is available immediately.

```bash
systemctl reboot
```

#### 4. Add SSH key to GitHub
The setup generates `~/.ssh/id_ed25519` and prints the public key. Add it at:
https://github.com/settings/ssh/new

### Agent route

#### 1. Bootstrap Node + Claude Code
```bash
curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
source ~/.nvm/nvm.sh
nvm install --lts
curl -fsSL https://claude.ai/install.sh | bash
```

#### 2. Clone the repo and let Claude run the setup
```bash
git clone https://github.com/cole-titze/desktop-setup.git
cd desktop-setup
claude "Run bash bazzite/setup.sh -y to fully set up this Bazzite machine"
```

#### 3. Reboot
```bash
systemctl reboot
```

#### 4. Add SSH key to GitHub
Claude will print the public key during the SSH step. Add it at:
https://github.com/settings/ssh/new

### Manual steps (both routes)
- Copy Minecraft world backups to `/opt/bedrock/data/worlds`
- Verify display output names match your hardware: run `kscreen-doctor -o` and update `OUTPUT_PRIMARY`/`OUTPUT_SECONDARY` in `~/scripts/resolution-toggle.sh` and `~/scripts/iphone-resolution-toggle.sh` if needed
- Sunshine (step 08.0) builds from source the first time, which takes a while (about 30 min). Pairing and the web UI login carry over from the old flatpak, if it was set up
- For Fallout 4 modding: follow the printed instructions from step 30 (GE-Proton, F4SE, LMO, base mods)
- For Skyrim Special Edition modding: follow the printed instructions from step 31 (GE-Proton, SKSE, LMO, base mods)
  - Step 31 also installs `~/scripts/skyrim-save-backup.sh`, which the SKSE launch wrapper runs before every launch: dated `.tar.gz` copies of the Saves folder plus `Plugins.txt`/`loadorder.txt`, tagged with the game version, in `~/Backups/Skyrim` (newest 20 kept). Run it by hand before changing mods, game version, or Proton.
  - Steam game updates break SKSE and most SKSE plugins (e.g. 1.6.1170 → 1.7.104). Steps 31 and 33 each end with an "After a game update" checklist. As of 1.7.104, SSE Engine Fixes and ENB Helper SE are skipped (no working build yet).
- For Fallout 4 ENB lighting: follow the printed instructions from step 32 (ENB binaries, NAC X)
- For Skyrim Special Edition ENB lighting: follow the printed instructions from step 33 (ENB binaries, Cathedral Weathers, Rudy ENB SE) — requires Skyrim's compatibility tool set to `GE-Proton9-27` specifically, not GE-Proton Latest, or ENB's shader effects black-screen/crash; see step 33's notes
- QRL miner (step 40): reboot afterwards so all huge pages are reserved, then right-click the desktop → **Add Widgets** → **Services** for the status/on-off card (QRL miner, Claude RC, Minecraft, Sunshine)

#### Streaming at the client's exact size (Sunshine)
Any Moonlight/Moonbeam client gets a desktop at exactly its own resolution, in either orientation (iPad 2752×2064, iPhone 2868×1320 or 1320×2868 portrait, a new device the same way), with no EDIDs, kernel arguments or reboots.

- Step `08.0` builds a native Sunshine with a small patch (`bazzite/files/sunshine/sunshine-kwin-virtual-output.patch`) and runs it as the user service `sunshine-native.service`. When a stream starts, Sunshine asks KWin for a virtual output (`Virtual-Sunshine`) at the client's size and streams it; the output exists only while the stream does
- Step `08.3` sets `capture = kwin`, `kwin_virtual_output = enabled` and `kwin_virtual_output_cmd` in `~/.config/sunshine/sunshine.conf`. The command, `~/scripts/sunshine-virtual-display`, sets the output's scale (2x when both sides are even and the longer side is at least 2200, the macOS rule), makes it the only enabled output, and sets Skyrim's/Fallout 4's `iSize` to match
- When the stream ends (disconnect or quit), the output disappears and KWin turns your monitors back on by itself. A resume gets a new output at the resuming device's size
- Your windows stay on the physical monitors, which are off while streaming, so the stream starts with just the wallpaper and panel: open what you need from there
- Set **Resolution** to native in the client (or a custom size equal to the screen): Sunshine makes whatever size the client asks for. Rotating mid-stream doesn't resize it; reconnect
- Rebuild or update: `bash bazzite/files/sunshine/build-sunshine.sh && ~/scripts/sunshinectl restart` (bump `SUNSHINE_COMMIT` in the script to update, and check the patch still applies). Log: `journalctl --user -t sunshine-virtual-display` and `~/.config/sunshine/sunshine.log`
- The patch is local only; upstream Sunshine's KWin capture can't create outputs yet

The two sections below are the older fixed-EDID displays. Streaming doesn't need them any more; the Desktop toggles (steps 05/07) still use them if the EDIDs are installed.

#### iPad streaming at 4:3 (Sunshine, legacy EDID display)
To stream at the iPad Pro 13" native resolution (2752×2064), create a virtual display and inject a custom EDID so the NVIDIA driver accepts the resolution.

**Step 1 — create the virtual display:**
```bash
crh
```
1. Choose **Add**
2. Select a **disconnected** port (e.g. `DP-2:disconnected`) — not your physical monitor
3. Resolution: `2752x2064`
4. Refresh rate: `120`
5. Use CVT timing: `Y`
6. Reduced blanking: `Y`
7. Interlaced: `n`
8. Margins: `n`
9. Always enabled: `Y`
10. Enter password and reboot when prompted

> Note: NVIDIA on Wayland ignores the kernel `video=` modedb for virtual displays, so DP-2 will only show 1024×768 after this reboot. The EDID step below is required.

**Step 2 — inject a custom EDID so NVIDIA accepts 2752×2064:**

2752×2064 at 120 Hz needs a ~763 MHz pixel clock, which is beyond the base EDID Detailed Timing Descriptor's 655.35 MHz field limit (2-byte, 10 kHz units) — a plain `crh`-injected EDID can only declare 2752×2064 at 60 Hz. To get 120 Hz at the native resolution, generate an EDID with a **DisplayID 1.3 extension** (Type I Detailed Timing, 3-byte pixel clock field, ~167 GHz headroom) instead:

```bash
node bazzite/files/generate-displayid-edid.mjs 2752 2064 120 IPD "iPad Pro 13" 264 /tmp/edid.bin
edid-decode -c /tmp/edid.bin   # confirm "EDID conformity: PASS" before it goes anywhere near the system
sudo mkdir -p /usr/local/lib/firmware/edid
sudo cp /tmp/edid.bin /usr/local/lib/firmware/edid/edid.bin
sudo mkdir -p /etc/dracut.conf.d/
echo 'install_items+=" /usr/local/lib/firmware/edid/edid.bin "' | sudo tee /etc/dracut.conf.d/edid.conf
sudo rpm-ostree kargs --append-if-missing="drm.edid_firmware=DP-2:edid/edid.bin"
systemctl reboot
```

This is self-contained (no external tool or npm dependency — pure Node, matching this repo's script style) and is a drop-in replacement for `crh`'s Add-EDID step: same output file, same dracut config, same karg. The base EDID block still carries a 2752×2064@60Hz fallback DTD, so anything that only reads the base block (or a GPU/driver that doesn't honor the DisplayID extension) still gets a sane mode.

> **DisplayID version matters and is GPU/driver-dependent.** DisplayID 2.0 (Type VII timing) is the "modern" choice on paper, but on an RTX 4070 Ti with NVIDIA driver 610.43.03, a DisplayID 2.0 block was read successfully (confirmed via `edid-decode` against `/sys/class/drm/cardN-DP-2/edid`) yet the 120 Hz timing never appeared in the KMS mode list — no kernel/driver log message either way, just silent. Switching to **DisplayID 1.3** (Type I timing — same 20-byte layout and pixel-clock encoding as Type VII, just an older section header) worked immediately and survived a reboot. NVIDIA's own dev forum shows inconsistent DisplayID support across GPU generations (1.3 working on some older Quadros where 2.0 didn't), so if 120 Hz doesn't show up in `kscreen-doctor -o` after this step, that's a real possibility for a given GPU/driver — not necessarily a mistake in the EDID itself. `generate-displayid-edid.mjs` only builds 1.3.
>
> If your setup can't get DisplayID honored at all, `crh`'s Add-EDID flow (see the iPhone streaming section below for the non-DisplayID hand-patch technique) still gets you a working 60 Hz virtual display.

Either way, the deployed EDID adds these kernel args:
```
firmware_class.path=/usr/local/lib/firmware
drm.edid_firmware=DP-2:edid/edid.bin
video=DP-2:e
```

> **Check `rpm-ostree kargs` after this step.** Step 1's `video=DP-2:2752x2064MR@120e` (explicit 120 Hz modeline from the "Refresh rate: 120" prompt) can be left behind alongside the bare `video=DP-2:e` from Step 2. If both are present, the stray 120 Hz modeline fights the 60 Hz EDID and NVIDIA rejects the atomic commit for *all* outputs — not just DP-2 — which looks like the whole desktop failing to boot ("Applying output configuration failed!" in the kwin log, or a plain black screen). Remove it if present:
> ```bash
> sudo rpm-ostree kargs --delete="video=DP-2:2752x2064MR@120e"
> ```
> Only `video=DP-2:e` should remain for DP-2.

**Step 3 — point Sunshine at the virtual display:**

In Sunshine's web UI (https://localhost:47990) under **Configuration → Audio/Video**, set **Display Number** to `DP-2`. Or edit directly:
```
~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine.conf
output_name = DP-2
```

**Step 4 — toggle physical monitors off when streaming:**

Click the **iPad Stream (4:3)** shortcut on the Desktop (or run `~/scripts/resolution-toggle.sh`) to disable both physical monitors (DP-1 and HDMI-A-1) so Sunshine captures only the virtual display. Click/run it again to re-enable them.

Since Skyrim/Fallout 4 launch via SKSE/F4SE directly (bypassing the Bethesda launcher's resolution picker — see the modding troubleshooting notes), this script also writes the matching resolution (2752x2064 for the iPad, or 2560x1440 for the physical monitor) into both games' prefs INIs each time it toggles, so the games render at the right resolution for whichever display is active without needing a picker.

**Step 5 — separate DP-2 from your primary display:**

KDE places newly-connected outputs at position `(0,0)` by default, same as your primary monitor. Since DP-1 and DP-2 then occupy the same desktop coordinates, DP-2 looks mirrored instead of being an independent extended display. Drag it to an empty area in System Settings → Display Configuration (or `kscreen-doctor output.DP-2.position.<x>,<y>`, e.g. placing it to the right of your rightmost physical monitor). KWin auto-saves the new position to `~/.config/kwinoutputconfig.json`, so this only needs doing once.

#### iPhone streaming at 19.5:9 (Sunshine, legacy EDID display)
To stream at the iPhone 14 Pro Max native resolution (2796×1290, landscape), create a second virtual display and inject a custom EDID, same as the iPad setup above but on a different port.

**Step 1 — create the virtual display:**
```bash
crh
```
1. Choose **Add**
2. Select a **disconnected** port (e.g. `DP-3:disconnected`) — confirm the exact free port name with `kscreen-doctor -o` first, since `DP-2` is already taken by the iPad virtual display
3. Resolution: `2796x1290`
4. Refresh rate: `120`
5. Use CVT timing: `Y`
6. Reduced blanking: `Y`
7. Interlaced: `n`
8. Margins: `n`
9. Always enabled: `Y`
10. Enter password and reboot when prompted

> Note: same as DP-2, NVIDIA on Wayland ignores the kernel `video=` modedb for virtual displays, so DP-3 will only show 1024×768 after this reboot until the EDID step below is done.

**Step 2 — inject a custom EDID so NVIDIA accepts 2796×1290:**

> **Do NOT use `crh`'s Add-EDID menu option for this second display.** `custom-resolution-helper`'s `addEdid()` always copies the staged file to the single fixed path `/usr/local/lib/firmware/edid/edid.bin` and appends a *separate* `drm.edid_firmware=DP-3:edid/edid.bin` kernel arg rather than merging it with the existing one. `edid_firmware` is a plain kernel **string** parameter (confirm with `modinfo drm | grep edid`) — specifying it twice on the command line means the *last* occurrence wins at boot, not both. Running Add-EDID a second time will overwrite the iPad's EDID file and silently drop DP-2's `drm.edid_firmware` mapping, breaking the already-working iPad display. This has to be done as a manual edit instead, because the driver's single string value supports a **comma-separated list of `connector:file` pairs**, and only a hand edit can combine them.

1. Craft the iPhone EDID: dump a real EDID from a connected physical output (`cat /sys/class/drm/card1-DP-1/edid`) as a template, hand-build an 18-byte Detailed Timing Descriptor for 2796×1290 (CVT-RB-style: fixed `H_FPORCH=48 H_SYNC=32 H_BLANK=160`, vertical blanking derived to hit a clean pixel-clock rounding), and overwrite the template's second descriptor slot (bytes 72–89, the "serial number" descriptor — starts with `00 00 00 FF`) with it, then recompute the base-block checksum (byte 127). This is the same technique the iPad's EDID used.
2. Check the pixel clock with `edid-decode` before it goes anywhere near the system. At 120 Hz, 2796×1290 computes to a ~470 MHz pixel clock — comfortably under the ~655 MHz EDID field cap (unlike the iPad's 2752×2064, which needed ~734 MHz at 120 Hz and had to drop to 60 Hz). Run `edid-decode -c` too and compare its warnings/failures against the *currently deployed* `/usr/local/lib/firmware/edid/edid.bin` — if the same failures appear on both, they're pre-existing artifacts of the template monitor's EDID, not something the edit introduced.
3. Copy the verified binary to a **distinct filename** (not `edid.bin`, which is already the iPad's):
   ```bash
   sudo mkdir -p /usr/local/lib/firmware/edid
   sudo cp <patched-edid> /usr/local/lib/firmware/edid/edid-dp3.bin
   ```
4. Add the new file to the dracut config so it's included in the initramfs, alongside the existing iPad entry — check `/etc/dracut.conf.d/edid.conf` first and add rather than replace:
   ```bash
   echo 'install_items+=" /usr/local/lib/firmware/edid/edid-dp3.bin "' | sudo tee -a /etc/dracut.conf.d/edid.conf
   ```
5. Replace the existing single-connector `drm.edid_firmware` karg with a combined comma-separated one covering both displays, **and** clean up Step 1's stray refresh-rate modeline, all in one atomic `rpm-ostree kargs` call — bundle every delete and append together rather than doing it in two passes, since an intermediate state would either drop the karg entirely or leave the stray modeline fighting the EDID:
   ```bash
   sudo rpm-ostree kargs \
     --delete-if-present="drm.edid_firmware=DP-2:edid/edid.bin" \
     --delete-if-present="video=DP-3:2796x1290MR@120e" \
     --append-if-missing="drm.edid_firmware=DP-2:edid/edid.bin,DP-3:edid/edid-dp3.bin" \
     --append-if-missing="video=DP-3:e"
   ```
6. Run `rpm-ostree kargs` afterward and confirm the output has **exactly one** `drm.edid_firmware=` entry listing both connectors, and `video=DP-2:e video=DP-3:e` with no other `video=DP-3:...` modeline, before rebooting:
   ```bash
   systemctl reboot
   ```

> If you ever need to `crh rm` or `crh remove-all` after this manual edit, be aware its removal logic also assumes the single-`edid.bin`/single-karg model — it won't know about `edid-dp3.bin` or the combined karg. Remove DP-3's entry by hand (adjust the comma-separated `drm.edid_firmware` list, delete `video=DP-3:e`, and `sudo rm /usr/local/lib/firmware/edid/edid-dp3.bin`) rather than running crh's remove flow against it.

**Step 3 — point Sunshine at the virtual display:**

Sunshine only has one global **Display Number** setting — the same one the iPad section above uses. Switching which resolution you stream at means changing this value, not adding a second one. In the web UI (https://localhost:47990) under **Configuration → Audio/Video**, set **Display Number** to `DP-3` when you want to stream to the iPhone (set it back to `DP-2` for the iPad). Or edit directly:
```
~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/sunshine.conf
output_name = DP-3
```

**Step 4 — toggle physical monitors off when streaming:**

Click the **iPhone Stream (19.5:9)** shortcut on the Desktop (or run `~/scripts/iphone-resolution-toggle.sh`) to disable both physical monitors so Sunshine captures only the virtual display. Click/run it again to re-enable them. This is a separate script/state file from the iPad's `resolution-toggle.sh`, so the two toggles don't interfere with each other.

Like the iPad toggle, this script also writes the matching resolution (2796x1290 for the iPhone, or 2560x1440 for the physical monitor) into both games' prefs INIs each time it toggles, since Skyrim/Fallout 4 launch via SKSE/F4SE directly and never show the Bethesda launcher's resolution picker.

**Step 5 — check DP-3's position:**

Unlike DP-2, KWin placed DP-3 immediately to the right of DP-2 automatically on first connect (no overlap) rather than defaulting to `(0,0)` — check `kscreen-doctor -o` and confirm its `Geometry` doesn't overlap another output before assuming this step is a no-op. If it does overlap, drag it to an empty area in System Settings → Display Configuration (or `kscreen-doctor output.DP-3.position.<x>,<y>`). KWin auto-saves this to `~/.config/kwinoutputconfig.json`, and `monitors-on-startup.sh` (step `06`) re-asserts a known-good position at every login regardless.

### Troubleshooting: physical monitors go black after setting up a virtual display

KWin remembers a separate saved layout per *set of connected outputs* in `~/.config/kwinoutputconfig.json` (the `"setups"` section). If `resolution-toggle.sh` or `iphone-resolution-toggle.sh` was ever run while the physical monitors plus one or both virtual displays (DP-2, DP-3) were connected, KWin saved that "physical monitors off" layout as the default for that exact combination of outputs — and will silently reapply it on every future boot the instant that same combination is connected, even before the toggle script runs again. This is what causes monitors to go black right after finishing the EDID setup above, and it looks like a driver/EDID bug but isn't. Adding DP-3 means there are now more possible output combinations that can get poisoned this way, not just the DP-1+HDMI-A-1+DP-2 case.

This isn't a one-time fix: KWin overwrites the saved layout with whatever the *live* enabled/disabled state was the last time that exact set of outputs was connected. So every time either toggle script disables the physical monitors for streaming, it re-poisons the saved layout for that combination — and shutting down or rebooting while in that state boots straight back into monitors-off, even if you fixed it once before.

The bootstrap installs `~/scripts/monitors-on-startup.sh` (step `06`) as an XDG autostart entry specifically to work around this: ~8 seconds into every login, it unconditionally force-enables DP-1 and HDMI-A-1, sets DP-1 as primary, and repositions DP-2 and DP-3, regardless of what KWin last saved. This is the actual fix — don't rely on manually re-enabling monitors after each reboot.

If you need to recover immediately without waiting for a login (or the autostart script isn't installed yet):
```bash
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-$(basename "$(ls -d /run/user/$(id -u)/wayland-[0-9] 2>/dev/null | head -n1)")}"
kscreen-doctor output.DP-1.enable output.HDMI-A-1.enable
```
`.enable`/`.disable`/`.position.`/`.priority.` are safe to run this way. **Never run `kscreen-doctor output.<name>.mode.<resolution>`** — that specific subcommand blacks out the screen on NVIDIA/Wayland regardless of which output it targets.

If the display doesn't come back at all, SSH into the machine from another device (sshd is enabled by default via the bootstrap) and run the same `kscreen-doctor` command — it works headless. Ctrl+Alt+F3 for a TTY is the fallback of last resort.

### Troubleshooting: Sunshine (native)

- **No video, or "Failed to initialize video capture"**: check `~/.config/sunshine/sunshine.log` for `[kwingrab]` lines. Sunshine needs KWin's screencast permission, which it grants itself by writing `~/.local/share/applications/dev.lizardbyte.app.Sunshine.kwin<N>.desktop` (with `X-KDE-Wayland-Interfaces=zkde_screencast_unstable_v1`) on its first start and waiting 3 s; if KWin didn't pick it up in time, restart Sunshine once (`~/scripts/sunshinectl restart`)
- **Software encoding (libx264) instead of NVENC**: the binary must run on the host, not inside the `sunshine-build` distrobox, which has no NVIDIA driver libraries
- **Monitors stay off after a stream**: KWin restores them when the virtual output goes; if it ever doesn't, run the recovery command in the section above, or `~/scripts/sunshinectl restart`
- The old flatpak (`dev.lizardbyte.app.Sunshine`) stays installed but disabled. Going back: `systemctl --user disable --now sunshine-native.service && systemctl --user enable --now app-dev.lizardbyte.app.Sunshine.service`. Its local accept-prompt fix was `flatpak permission-set kde-authorized remote-desktop dev.lizardbyte.app.Sunshine yes` (and `screencast`)

---

## macOS

Sets up the MacBook as a Sunshine host for Moonlight/Moonbeam. Nothing here starts on its own: start Sunshine (`open -a Sunshine`) when you want to stream, and quit it from its menu bar icon after.

This only covers streaming. The rest of the MacBook setup lives in [ansible-setup](https://github.com/cole-titze/ansible-setup): tools, iCloud files and keys, and the scheduled jobs (nightly backup, login apps). See `mac-playbooks/macbook-setup.md` there, and run that first on a new Mac.

### Run
```bash
git clone https://github.com/cole-titze/desktop-setup.git
cd desktop-setup
bash macos/setup.sh
```
Requires [Homebrew](https://brew.sh). Every step pauses for confirmation.

### Privacy on this Mac
The MacBook keeps privacy grants tight, and Sunshine doesn't change that:
- **Terminal (where Claude Code runs) and Ansible's Python get Documents access only.** Never iCloud Drive, never Full Disk Access. The nightly backup is built around this (see ansible-setup's `macbook-setup.md`).
- **Sunshine** gets only what streaming needs: Screen & System Audio Recording, Accessibility and Microphone. No Files & Folders or Full Disk Access.
- Grant Sunshine's permissions to the **Sunshine** app, not to Terminal, so Terminal doesn't gain screen recording or input control. Start it from Finder or with `open -a Sunshine`, not by running its binary in Terminal, which would make macOS ask on *Terminal's* behalf. If a prompt ever names Terminal, deny it.
- No AI agents run on the Mac, and nothing here starts automatically.

### Manual steps
- Grant Sunshine **Screen & System Audio Recording**, **Accessibility** and **Microphone** (step `11` opens the panes)
- Turn on **Screen Sharing** for your user only (step `20` opens Sharing settings)
- Allow Sunshine through the firewall (step `12`; usually nothing to do, since the signed app is allowed already)
- Build the virtual-display helper (step `13`, needs the Xcode command line tools), then restart Sunshine
- Start it with `open -a Sunshine`, set its login at `https://localhost:47990` (save it to Passwords), and pair Moonbeam: add host `10.42.0.60` (port blank, i.e. 47989), then enter the PIN Moonbeam shows on the web UI's PIN tab. The web UI only works on the Mac, so when you're away, enter the PIN through a Moonbeam VNC session to the Mac

### Virtual display sized to the client
Step `13` builds `sunshine-virtual-display` (from `macos/files/sunshine-virtual-display.m`) into `~/.local/bin` and adds it to Sunshine's `global_prep_cmd`. When a stream starts, it creates a virtual display at the client's resolution and frame rate (2752×2064@120 for the iPad, 2796×1290 for the iPhone, and so on) and makes it the main display (the one Sunshine streams), with your monitors moved to its right. Your monitors keep showing whatever was on them; the stream shows the virtual display. When the stream ends, it removes the display and restores the monitors' arrangement and resolutions. It's like Jump Desktop's "fit to client" display, but on stock Sunshine.
- **Quit the app in Moonbeam** (Quit App, or Disconnect with Moonbeam's *Quit App on Disconnect* setting on) to remove it right away. Starting the app again from another device gives that device its size; resuming keeps the old one. Sunshine runs the undo command only on quit. After a plain disconnect the display stays for 10 minutes so a resume lands on it (iOS disconnects whenever Moonbeam goes to the background), then it's removed. Resuming after that streams your normal monitor until you quit and start the app again. Change the wait with `"SVD_IDLE_MINUTES": "30"` in the `env` block of `~/.config/sunshine/apps.json`
- Clients whose longer side is 2200 px or more get a HiDPI (2×) mode, so the iPad shows 1376×1032 points instead of tiny text, and a phone held vertically (1290×2796) shows 645×1398; smaller ones get their exact resolution at 1×
- Start Sunshine while you're logged in (it can't start capturing on the lock screen)
- Needs Sunshine v2026.1208 or later (step `10` pins it). The 9/14 release captured with AVFoundation, which got no frames from a display added after Sunshine started (no video, then Sunshine hung), and aimed the mouse at the display that was main at startup
- Nothing runs outside a stream. If Sunshine stops mid-stream, the helper removes the display by itself
- Log: `~/Library/Logs/sunshine-virtual-display.log`. Run it by hand with `sunshine-virtual-display start 2752 2064 120`, `... status` and `... stop`
- It uses a private macOS API (`CGVirtualDisplay`, the one Jump, BetterDisplay and DeskPad use), so a macOS update can break it. Rerun step `13` after macOS or Xcode updates
- macOS won't remove a virtual display while every physical monitor is asleep, because it would be the last active display. The helper wakes the monitors (as a key press would) before it adds or removes the display. If a stale "Sunshine Virtual Display" is ever left over, waking the Mac (`caffeinate -u -t 2`) clears it

### The lock screen
Sunshine runs inside your logged-in session. When the Mac is locked, the stream shows black or freezes, and Sunshine's keystrokes can't reach the password field. After a restart, Sunshine isn't running at all, because nobody is logged in. Apple's Screen Sharing works at the lock screen, so:

1. In Moonbeam, add the Mac a second time as a **VNC** host (same IP, your Mac username and password)
2. Locked? Connect over VNC, type the password, and disconnect
3. Start the Sunshine stream

Keystrokes over VNC aren't encrypted on the network (only the login is). Do this on home Wi-Fi, or over Tailscale when away. With FileVault on, a restart needs the password at the pre-boot screen, which neither tool can reach, so don't restart the Mac remotely.

### Sunshine on macOS caveats
- Step `10` installs LizardByte's notarized `Sunshine.app` from a pinned GitHub release (checksum and Developer ID checked), not the Homebrew formula: the Homebrew build is ad-hoc signed, so every rebuild lost the privacy grants and firewall rule. To update, change `TAG` and `SHA256` in step `10` and rerun it; the grants carry over
- The web UI only answers on the Mac itself (`origin_web_ui_allowed = pc` in `~/.config/sunshine/sunshine.conf`); pair from the Mac or over Screen Sharing
- The log (`~/.config/sunshine/sunshine.log`) says "Please activate it in ... Screen Recording" when a grant is missing
- **H.264 only** (`hevc_mode = 1`, `av1_mode = 1`, set by step `10`): with 10-bit HEVC the picture froze while the mouse still moved, and the log repeated "Encoder did not produce IDR frame when requested"
- Audio needs Sunshine in **both** parts of Screen & System Audio Recording (the screen list and "System Audio Recording Only"); otherwise the log says "Failed to setup system audio tap"
- Tested on macOS 27.2 (M1 Pro)
- Upstream marks it **experimental**; gamepads may not work
- Moonlight clients don't forward Command — Right Option acts as Command
- System audio is captured natively on macOS 14+ (leave Audio Sink blank; no BlackHole needed)

---

## What gets installed

### Kubuntu
| Step | What |
|------|------|
| 00 | System update + essentials |
| 01 | KDE wallpaper |
| 02 | NVIDIA autostart |
| 03 | Disk config |
| 05 | OS/KDE settings |
| 06 | Claude Code |
| 10 | CLI packages (htop, neovim, jq, etc.) |
| 20 | Steam |
| 25–28 | Steam autostart, Sunshine, Remote Play |
| 30 | .NET 9, nvm/Node LTS, GitHub CLI, sqlpackage |
| 31 | Git config |
| 40–45 | VS Code + settings |
| 50 | Docker |
| 60–66 | Minecraft Bedrock server + systemd + backups |
| 80–85 | SSH keygen + sshd |
| 90 | Cleanup |

### Bazzite
| Step | What |
|------|------|
| 05 | iPad resolution toggle script (`~/scripts/resolution-toggle.sh`) + Desktop shortcut |
| 06 | Monitors-on-startup autostart script — forces physical monitors back on at every login |
| 07 | iPhone resolution toggle script (`~/scripts/iphone-resolution-toggle.sh`) + Desktop shortcut |
| 08.0 | Sunshine, native build patched for a virtual display at the client's size: builds in a `sunshine-build` distrobox, installs to `~/.local/opt/sunshine`, runs as `sunshine-native.service` (replaces the flatpak, keeping its pairing) |
| 08.1 | Sunshine apps — Desktop (wallpaper cover) + Steam Big Picture (opens on connect, closes when the stream ends) |
| 08.2 | `~/scripts/sunshinectl` — Sunshine status (ready / client connected / streaming / hung), on/off, restart |
| 08.3 | `~/scripts/sunshine-virtual-display` + `sunshine.conf` keys: every stream gets a display at the client's exact size, and the monitors come back when it ends |
| 09 | Window snap layouts — Shift+drag snaps to left/right halves on DP-1 and top/bottom halves on the vertical HDMI-A-1 (log out/in to apply) |
| 10 | psql, htop, neovim, jq, etc. (rpm-ostree), gh CLI, .NET 11, sqlpackage, nvm/Node LTS |
| 11 | Git config |
| 12–13 | VS Code (Flatpak) + settings |
| 14 | Claude Code |
| 14.1 | Claude Code Remote Control — runs `claude remote-control` in the background from boot (no window) so you can open a session from the Claude phone app; `~/scripts/claude-rcctl on\|off\|status`. Run `claude` in a terminal once first to log in |
| 15 | SSH keygen + enable sshd |
| 20–22 | Minecraft Bedrock server (Podman) + systemd + backups |
| 23 | `~/scripts/bedrockctl` — Minecraft server status, players online, start/stop without a password prompt |
| 30 | Fallout 4 modding — GE-Proton, F4SE, LMO (Linux Mod Organizer), base stability mods |
| 31 | Skyrim Special Edition modding — GE-Proton, SKSE, LMO (Linux Mod Organizer), base stability mods |
| 32 | Fallout 4 ENB lighting — ENB binaries, NAC X (bundled ENB preset) |
| 33 | Skyrim Special Edition ENB lighting — ENB binaries, Cathedral Weathers, Rudy ENB SE (requires GE-Proton9-27, not Latest) |
| 40 | QRL CPU miner — rootless Podman Quadlet (12 of 16 threads), 2.5 GiB huge pages, starts at boot, pauses automatically while a Steam game runs or Sunshine/Moonlight is in use (the miner otherwise makes Sunshine hang), and restarts Sunshine if it hangs anyway. `~/scripts/qrl-minerctl on\|off\|status` (status and on/off are also in the Services widget, step 41). Prompts for the wallet (or set `QRL_WALLET_ADDRESS`) |
| 41 | "Services" desktop widget — one compact card: QRL miner (with hashrate), Claude RC, Minecraft (players online), Sunshine and RGB, each with status and on/off (Sunshine also restart) |
| 42 | RGB on/off — OpenRGB flatpak + `~/scripts/rgbctl on\|off\|status` for the GPU, motherboard and RAM lighting (also the RGB row of the Services widget); the state is re-applied at every boot. RAM needs the `acpi_enforce_resources=lax` karg (the step prints the command) |

### macOS
| Step | What |
|------|------|
| 00 | Checks for Homebrew, `brew update` |
| 10 | Sunshine (LizardByte's notarized app, pinned release) |
| 11 | Opens the privacy panes Sunshine needs (Screen Recording, Accessibility) |
| 12 | Allows Sunshine through the macOS firewall |
| 13 | Virtual display sized to the client while streaming (`sunshine-virtual-display`) |
| 20 | Checks Screen Sharing (port 5900) and opens Sharing settings if it's off |
