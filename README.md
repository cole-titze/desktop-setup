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
- Restore the Minecraft world: step 24 prints a prompt to paste into Claude Code on the MacBook (it finds a world backup, copies it here, and writes the prompt for this PC's Claude to restore it)
- Sunshine (step 08.0) builds from source the first time, which takes a while (about 30 min). Pairing and the web UI login carry over from the old flatpak, if it was set up
- For Fallout 4 modding: follow the printed instructions from step 30 (GE-Proton, F4SE, LMO, base mods)
- For Skyrim Special Edition modding: follow the printed instructions from step 31 (GE-Proton, SKSE, LMO, base mods)
  - Step 31 also installs `~/scripts/skyrim-save-backup.sh`, which the SKSE launch wrapper runs before every launch: dated `.tar.gz` copies of the Saves folder plus `Plugins.txt`/`loadorder.txt`, tagged with the game version, in `~/Backups/Skyrim` (newest 20 kept). Run it by hand before changing mods, game version, or Proton.
  - Save backups leave the PC every night (step 45): the backup Pi pulls the newest 10 at 4:10 and the MacBook copies them into iCloud `backups/skyrim/` at 4:30 (ansible-setup), with a Discord alert if either fails. Needs a Pi-hole DHCP reservation for this PC's 10.42.0.50, and after a reinstall the new SSH host key in ansible-setup's `backup-node-jobs.yml`. Steam Cloud only keeps a few saves and no SKSE co-saves
  - Controller loadouts: SkyUI favorite groups: D-pad left/right = Groups 1/2, touchpad left/right touch = Groups 3/4, D-pad down = Group 5 (step 31, H.3; Steam side in step 44's list). Group hotkeys live in the save, so bind them in game per character. D-pad down needs `~/scripts/skyrim-controlmap-favorites-up.py`: it builds a LIMO zip that moves Favorites off D-pad down (vanilla binds it to up and down). Run step 31's `protontricks 489830 -q vcrun2022` (C.6) before adding new SKSE plugins: the prefix's 2016 VC++ runtime makes current builds fail to load.
  - Steam game updates break SKSE and most SKSE plugins (e.g. 1.6.1170 → 1.7.104). Steps 31 and 33 each end with an "After a game update" checklist. As of 1.7.104, SSE Engine Fixes and ENB Helper SE are skipped (no working build yet).
- For Fallout 4 ENB lighting: follow the printed instructions from step 32 (ENB binaries, NAC X)
- For Skyrim Special Edition ENB lighting: follow the printed instructions from step 33 (ENB binaries, Cathedral Weathers, Rudy ENB SE) — requires Skyrim's compatibility tool set to `GE-Proton9-27` specifically, not GE-Proton Latest, or ENB's shader effects black-screen/crash; see step 33's notes
- QRL miner (step 40): reboot afterwards so all huge pages are reserved, then right-click the desktop → **Add Widgets** → **Services** for the status/on-off card (QRL miner, Claude RC, Minecraft, Sunshine)
- Steam settings (step 44 prints this list; Steam keeps them in your home folder, not your account, so a reinstall that wipes it loses them):
  - Use the desktop Steam window (Steam → Settings); Big Picture hides some of these
  - **In Game → Overlay Performance Monitor:** pick a corner; lowest level = fps only, higher levels add CPU/GPU/RAM use
  - **Downloads → Allow downloads during gameplay:** off
  - **Downloads → Shader Pre-Caching:** on, plus **Allow background processing of Vulkan shaders**. Skip on the "Processing Vulkan shaders" screen is always safe
  - **Compatibility → Enable Steam Play for all other titles:** on
  - Per game (Properties → Compatibility): **Skyrim SE = GE-Proton9-27** exactly (ENB breaks on Latest, step 33), **Fallout 4 = Proton-GE Latest**
  - Skyrim SE controller layout (Properties → Controller → Edit layout, PS5 pad), for the SkyUI favorite groups (step 31, H.3): touchpad split into halves, **left touch `;` (Group 3), right touch `'` (Group 4), clicks unbound**. A click is also a touch, and SkyUI drops a click key sent right after the touch key. Plain keys only: numpad keys arrive as Insert/arrows with Num Lock off, and Insert is ENB's screenshot key. To edit the file instead, close Steam fully first: `Steam Controller Configs/<id>/config/489830/controller_ps5.vdf`, bindings `key_press SEMICOLON`, `SINGLE_QUOTE`. SkyUI's bind box ignores keyboard keys in gamepad mode, so bind the touch keys with `bGamepadEnable=0` in `SkyrimPrefs.ini`, then set it back to 1 (step 31, H.3)
  - If the fps overlay doesn't show in a game: Launch Options `MANGOHUD_CONFIG=fps_only mangohud %command%`
- Dock "Force Quit" (step 43): right-click an open app on the dock → **Force Quit…**, then confirm, kills it immediately (unsaved work is lost); for a Steam game, the whole game. After a Plasma update the entry disappears until you re-run `bash bazzite/steps/43-dock-force-quit.sh`

#### Streaming at the client's exact size (Sunshine)
Any Moonlight/Moonbeam client gets a desktop at exactly its own resolution, in either orientation (iPad 2752×2064, iPhone 2868×1320 or 1320×2868 portrait, a new device the same way), with no EDIDs, kernel arguments or reboots.

- Step `08.0` builds a native Sunshine with a small patch (`bazzite/files/sunshine/sunshine-kwin-virtual-output.patch`) and runs it as the user service `sunshine-native.service`. When a stream starts, Sunshine asks KWin for a virtual output (`Virtual-Sunshine`) at the client's size and streams it; the output exists only while the stream does
- Step `08.3` sets `capture = kwin`, `kwin_virtual_output = enabled` and `kwin_virtual_output_cmd` in `~/.config/sunshine/sunshine.conf`. The command, `~/scripts/sunshine-virtual-display`, sets the output's scale (2x when both sides are even and the longer side is at least 2200, the macOS rule), its refresh rate to the frame rate chosen in the client (60, 90, 120…), makes it the only enabled output, and sets Skyrim's/Fallout 4's `iSize` to match
- It also sets `gamepad = ds5`, so the client's controller always shows up as a DualSense (PlayStation prompts, gyro, touchpad) rather than "auto" picking an Xbox pad
- When the stream ends (disconnect or quit), the output disappears and KWin turns your monitors back on by itself. A resume gets a new output at the resuming device's size
- Your windows stay on the physical monitors, which are off while streaming, so the stream starts with just the wallpaper and panel: open what you need from there
- Set **Resolution** to native in the client (or a custom size equal to the screen): Sunshine makes whatever size the client asks for. Rotating mid-stream doesn't resize it; reconnect
- Rebuild or update: `bash bazzite/files/sunshine/build-sunshine.sh && ~/scripts/sunshinectl restart` (bump `SUNSHINE_COMMIT` in the script to update, and check the patch still applies). Log: `journalctl --user -t sunshine-virtual-display` and `~/.config/sunshine/sunshine.log`
- The patch is local only; upstream Sunshine's KWin capture can't create outputs yet

Before this, streaming used two fixed virtual displays made with custom EDIDs (DP-2 for the iPad, DP-3 for the iPhone) and Desktop toggles. They were removed on 12-09. To remove them on a machine that still has them:
```bash
sudo rpm-ostree kargs --delete-if-present="drm.edid_firmware=DP-2:edid/edid.bin,DP-3:edid/edid-dp3.bin" \
  --delete-if-present="video=DP-2:e" --delete-if-present="video=DP-3:e" \
  --delete-if-present="firmware_class.path=/usr/local/lib/firmware"
sudo rm -rf /etc/dracut.conf.d/edid.conf /usr/local/lib/firmware/edid
systemctl reboot
```
Check `rpm-ostree kargs` first: the values must match exactly, and `firmware_class.path` should only go if nothing else lives under `/usr/local/lib/firmware`.

### Troubleshooting: physical monitors stay off

KWin saves an enabled/disabled layout per *set of connected outputs* in `~/.config/kwinoutputconfig.json` (the `"setups"` section) and reapplies it whenever that set is connected again. While streaming, the set includes `Virtual-Sunshine` and the saved layout has the monitors off; when the stream ends, the set without it comes back with the monitors on. If they ever stay off (or a boot comes up black), `~/scripts/monitors-on-startup.sh` (step `06`) forces them on ~8 s into every login, and you can do the same by hand:
```bash
export XDG_RUNTIME_DIR="/run/user/$(id -u)"
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-$(basename "$(ls -d /run/user/$(id -u)/wayland-[0-9] 2>/dev/null | head -n1)")}"
kscreen-doctor output.DP-1.enable output.HDMI-A-1.enable
```
`.enable`/`.disable`/`.position.`/`.priority.`/`.scale.` are safe to run this way. **Never run `kscreen-doctor output.<name>.mode.<resolution>`**: it blacks out the screen on NVIDIA/Wayland. If the display doesn't come back at all, SSH in from another device (sshd is enabled by the bootstrap) and run the same command; Ctrl+Alt+F3 for a TTY is the last resort.

### Troubleshooting: Sunshine (native)

- **No video, or "Failed to initialize video capture"**: check `~/.config/sunshine/sunshine.log` for `[kwingrab]` lines. Sunshine needs KWin's screencast permission, which it grants itself by writing `~/.local/share/applications/dev.lizardbyte.app.Sunshine.kwin<N>.desktop` (with `X-KDE-Wayland-Interfaces=zkde_screencast_unstable_v1`) on its first start and waiting 3 s; if KWin didn't pick it up in time, restart Sunshine once (`~/scripts/sunshinectl restart`)
- **Software encoding (libx264) instead of NVENC**: the binary must run on the host, not inside the `sunshine-build` distrobox, which has no NVIDIA driver libraries
- **Monitors stay off after a stream**: KWin restores them when the virtual output goes; if it ever doesn't, run the recovery command in the section above, or `~/scripts/sunshinectl restart`
- Step 08.0 uninstalls the old flatpak (`dev.lizardbyte.app.Sunshine`) but keeps its config in `~/.var/app`. Going back: `flatpak install -y flathub dev.lizardbyte.app.Sunshine && systemctl --user disable --now sunshine-native.service && systemctl --user enable --now app-dev.lizardbyte.app.Sunshine.service`. Its local accept-prompt fix was `flatpak permission-set kde-authorized remote-desktop dev.lizardbyte.app.Sunshine yes` (and `screencast`)

---

## macOS

Sets up the MacBook as a Sunshine host for Moonlight/Moonbeam. Sunshine starts at login through ansible-setup's `com.coletitze.login-apps` LaunchAgent (`mac-playbooks/scheduled-jobs`); start it by hand with `open -a Sunshine`. It can't start before you log in, so after a restart unlock over Screen Sharing first.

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
- No AI agents run on the Mac. The only thing that starts automatically is Sunshine, at login (from ansible-setup's login-apps job).

### Manual steps
- Grant Sunshine **Screen & System Audio Recording**, **Accessibility** and **Microphone** (step `11` opens the panes)
- Turn on **Screen Sharing** for your user only (step `20` opens Sharing settings)
- Allow Sunshine through the firewall (step `12`; usually nothing to do, since the signed app is allowed already)
- Build the virtual-display helper (step `13`, needs the Xcode command line tools), then restart Sunshine
- Start it with `open -a Sunshine`, set its login at `https://localhost:47990` (save it to Passwords), and pair Moonbeam: add host `10.42.0.60` (port blank, i.e. 47989), then enter the PIN Moonbeam shows on the web UI's PIN tab. The web UI only works on the Mac, so when you're away, enter the PIN through a Moonbeam VNC session to the Mac

### Virtual display sized to the client
Step `13` builds `sunshine-virtual-display` (from `macos/files/sunshine-virtual-display.m`) into `~/.local/bin` and adds it to Sunshine's `global_prep_cmd`. When a stream starts, it creates a virtual display at the client's resolution and frame rate (2752×2064@120 for the iPad, 2796×1290 for the iPhone, and so on) and makes it the main display (the one Sunshine streams), with your monitors moved to its right. Your monitors keep showing whatever was on them; the stream shows the virtual display. When the stream ends, it removes the display and restores the monitors' arrangement and resolutions.
- **Quit the app in Moonbeam** (Quit App, or Disconnect with Moonbeam's *Quit App on Disconnect* setting on) to remove it right away. Starting the app again from another device gives that device its size; resuming keeps the old one. Sunshine runs the undo command only on quit. After a plain disconnect the display stays for 10 minutes so a resume lands on it (iOS disconnects whenever Moonbeam goes to the background), then it's removed. Resuming after that streams your normal monitor until you quit and start the app again. Change the wait with `"SVD_IDLE_MINUTES": "30"` in the `env` block of `~/.config/sunshine/apps.json`
- Clients whose longer side is 2200 px or more get a HiDPI (2×) mode, so the iPad shows 1376×1032 points instead of tiny text, and a phone held vertically (1290×2796) shows 645×1398; smaller ones get their exact resolution at 1×
- Start Sunshine while you're logged in (it can't start capturing on the lock screen)
- Needs Sunshine v2026.1208 or later (step `10` pins it). The 9/14 release captured with AVFoundation, which got no frames from a display added after Sunshine started (no video, then Sunshine hung), and aimed the mouse at the display that was main at startup
- Nothing runs outside a stream. If Sunshine stops mid-stream, the helper removes the display by itself
- Log: `~/Library/Logs/sunshine-virtual-display.log`. Run it by hand with `sunshine-virtual-display start 2752 2064 120`, `... status` and `... stop`
- It uses a private macOS API (`CGVirtualDisplay`, the one BetterDisplay and DeskPad use), so a macOS update can break it. Rerun step `13` after macOS or Xcode updates
- macOS won't remove a virtual display while every physical monitor is asleep, because it would be the last active display. The helper wakes the monitors (as a key press would) before it adds or removes the display. If a stale "Sunshine Virtual Display" is ever left over, waking the Mac (`caffeinate -u -t 2`) clears it
- At stream start the helper waits (up to 6 s, `SVD_WAKE_SECONDS`) until every monitor is awake and has kept the same display ID for 1.5 s, and only then adds the display. If they don't settle in time, that stream gets your normal main display at its own size. Adding the display while the monitors were still waking (a stream started with the Mac locked and asleep, 12-10) left macOS unable to capture the real monitors: Screen Sharing showed black until a logout. Every stream start takes about 2 s longer for this
- **Screen Sharing black?** Log out (from a Sunshine stream: Apple menu → Log Out), which restarts WindowServer; Screen Sharing works at the login window.

### The lock screen
Sunshine runs inside your logged-in session. Since v2026.1208 (ScreenCaptureKit) a stream started while the Mac is locked shows the lock screen and could be used (seen 12-10); the 9/14 release showed black there. After a restart, Sunshine isn't running at all, because nobody is logged in (it starts at login, see above). Apple's Screen Sharing works at the login window, so it's still the way in after a restart:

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
| 06 | Monitors-on-startup autostart script — forces physical monitors back on at every login |
| 08.0 | Sunshine, native build patched for a virtual display at the client's size: builds in a `sunshine-build` distrobox, installs to `~/.local/opt/sunshine`, runs as `sunshine-native.service` (replaces the flatpak, keeping its pairing) |
| 08.1 | Sunshine apps — Desktop (wallpaper cover) + Steam Big Picture (opens on connect, closes when the stream ends) |
| 08.2 | `~/scripts/sunshinectl` — Sunshine status (ready / client connected / streaming / hung), on/off, restart |
| 08.3 | `~/scripts/sunshine-virtual-display` + `sunshine.conf` keys: every stream gets a display at the client's exact size, and the monitors come back when it ends; `gamepad = ds5` (controllers appear as a DualSense) |
| 09 | Window snap layouts — Shift+drag snaps to left/right halves on DP-1 and top/bottom halves on the vertical HDMI-A-1 (log out/in to apply) |
| 10 | psql, htop, neovim, jq, etc. (rpm-ostree), gh CLI, .NET 11, sqlpackage, nvm/Node LTS |
| 11 | Git config |
| 12–13 | VS Code (Flatpak) + settings |
| 14 | Claude Code |
| 14.1 | Claude Code Remote Control — runs `claude remote-control` in the background from boot (no window) so you can open a session from the Claude phone app; `~/scripts/claude-rcctl on\|off\|status`. Run `claude` in a terminal once first to log in |
| 15 | SSH keygen + enable sshd |
| 20–22 | Minecraft Bedrock server (Podman) + systemd + backups |
| 23 | `~/scripts/bedrockctl` — Minecraft server status, players online, start/stop without a password prompt |
| 24 | Minecraft world restore (printed only): a prompt to paste into Claude Code on the MacBook, which finds a world backup, copies it to this PC and writes the prompt for this PC's Claude to restore it |
| 30 | Fallout 4 modding — GE-Proton, F4SE, LMO (Linux Mod Organizer), base stability mods |
| 31 | Skyrim Special Edition modding — GE-Proton, SKSE, LMO (Linux Mod Organizer), base stability mods |
| 32 | Fallout 4 ENB lighting — ENB binaries, NAC X (bundled ENB preset) |
| 33 | Skyrim Special Edition ENB lighting — ENB binaries, Cathedral Weathers, Rudy ENB SE (requires GE-Proton9-27, not Latest) |
| 40 | QRL CPU miner — rootless Podman Quadlet (12 of 16 threads), 2.5 GiB huge pages, starts at boot, pauses automatically while a Steam game runs or Sunshine/Moonlight is in use (the miner otherwise makes Sunshine hang), and restarts Sunshine if it hangs anyway. `~/scripts/qrl-minerctl on\|off\|status` (status and on/off are also in the Services widget, step 41). Prompts for the wallet (or set `QRL_WALLET_ADDRESS`). While paused for a game or stream, the miner's 2.5 GiB goes to the game; if memory is too fragmented to get it back, the PC reboots once nobody has used it for 5 minutes (no game, stream or Moonlight; checked every 5 min, with a 30 s notification offering Cancel first, and no second ask for 6 h after a Cancel) |
| 41 | "Services" desktop widget — one compact card: QRL miner (with hashrate), Claude RC, Minecraft (players online), Sunshine and RGB, each with status and on/off (Sunshine also restart) |
| 42 | RGB on/off — OpenRGB flatpak + `~/scripts/rgbctl on\|off\|status` for the GPU, motherboard, RAM, Razer mouse and Keychron keyboard lighting (also the RGB row of the Services widget); the state is re-applied at every boot. The mouse and keyboard must be on the KVM's pass-through USB ports (its keyboard/mouse ports emulate them), and when the KVM is on the other computer `rgbctl` says they weren't detected instead of failing. Switching the KVM back re-applies the state to the keyboard automatically. RAM needs the `acpi_enforce_resources=lax` karg (the step prints the command) |
| 43 | Dock "Force Quit…" — right-click an open app on the dock, confirm, and it's killed at once (a Steam game: the whole game). Removed automatically after a Plasma update until the step is re-run (`/update-bazzite` does that) |
| 44 | Steam settings checklist (printed only): fps overlay, no downloads while playing, shader pre-caching + background processing, Steam Play, Proton per game, Skyrim touchpad keys |
| 45 | Skyrim and Minecraft backups off the PC: lets the backup Pi read `~/Backups/Skyrim` and `~/Backups/Minecraft` (read-only rrsync rooted at `~/Backups`); the Pi pulls nightly and the Mac copies to iCloud (ansible-setup) |

### macOS
| Step | What |
|------|------|
| 00 | Checks for Homebrew, `brew update` |
| 10 | Sunshine (LizardByte's notarized app, pinned release) |
| 11 | Opens the privacy panes Sunshine needs (Screen Recording, Accessibility) |
| 12 | Allows Sunshine through the macOS firewall |
| 13 | Virtual display sized to the client while streaming (`sunshine-virtual-display`) |
| 20 | Checks Screen Sharing (port 5900) and opens Sharing settings if it's off |
