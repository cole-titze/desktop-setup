# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

Desktop bootstrap scripts for three setups:
- **`kubuntu/`** — Kubuntu 24.04 LTS full desktop: KDE Plasma settings, dev tools, Steam/Sunshine for remote gaming, Docker, Minecraft Bedrock server, SSH
- **`bazzite/`** — Bazzite (Fedora-based immutable OS): dev tools + Minecraft only (Steam/gaming is pre-installed on Bazzite)
- **`macos/`** — the MacBook as a Sunshine host: Homebrew Sunshine, privacy permission panes, Screen Sharing for unlocking. Streaming only: the rest of the Mac setup, including its backup LaunchAgents, is in the ansible-setup repo (`mac-playbooks/macbook-setup.md`, `mac-playbooks/scheduled-jobs/`). Don't duplicate those here.

## Running the bootstrap

```bash
# Kubuntu — full run (interactive)
bash kubuntu/setup.sh

# Bazzite — full run (interactive)
bash bazzite/setup.sh

# Run a single step directly
bash bazzite/steps/05-resolution-toggle.sh
```

## Architecture

Each `setup.sh` discovers all `steps/*.sh` files, sorts them by filename, and runs them in order, pausing for confirmation between each. Steps are plain bash with `set -euo pipefail`.

**Kubuntu step numbering:**
- `00–09` — OS prep (apt update, essentials)
- `10–19` — CLI packages
- `20–29` — Gaming layer (Steam, Sunshine/Moonlight)
- `30–39` — Dev toolchain (.NET 9, nvm/Node LTS, GitHub CLI, sqlpackage, Claude Code)
- `40–49` — IDE (VS Code + settings)
- `50–59` — Containers (Docker)
- `60–69` — Services (Minecraft Bedrock server via Docker + systemd + backup hook)
- `80–89` — SSH (keygen, sshd)
- `90–99` — Cleanup

**Bazzite step numbering:**
- `05` — iPad resolution toggle script + Desktop shortcut
- `06` — Monitors-on-startup autostart script (forces physical monitors back on at every login)
- `07` — iPhone virtual-display toggle script + Desktop shortcut (mirrors 05, separate state file)
- `08.0` — Sunshine KDE portal pre-authorization (remote-desktop + screencast) so Moonlight can connect without a local accept prompt each session
- `08.1` — Sunshine apps: Desktop + Steam Big Picture with cover art (`files/sunshine/`)
- `08.2` — `~/scripts/sunshinectl` (Sunshine status/on/off/restart, for the Services widget)
- `09` — KWin custom tile layouts (Shift+drag snap zones): DP-1 two side-by-side halves, vertical HDMI-A-1 two stacked halves
- `10–15` — Dev toolchain (rpm-ostree CLI tools, gh, .NET, nvm/Node, VS Code, Claude Code, SSH)
- `14.1` — Claude Code Remote Control: `claude-rc` user service (`claude remote-control` in `~`, starts at boot via linger, no window) so sessions can be opened from the Claude phone app and `~/scripts/claude-rcctl`
- `20–22` — Minecraft Bedrock server (Podman) + systemd + backup hook
- `23` — `~/scripts/bedrockctl` (Minecraft server status/players/start/stop, for the Services widget) and a polkit rule letting this user start/stop `bedrock.service` without a password
- `40` — QRL CPU miner: rootless Quadlet (`~/.config/containers/systemd/qrl-miner.container`) + `vm.nr_hugepages` sysctl + linger, `~/scripts/qrl-minerctl`, watcher user service (pauses for Steam games, Sunshine startup, Moonlight and streaming; heals a hung Sunshine)
- `41` — "Services" Plasma desktop widget: one compact card with a row each for the QRL miner, Claude RC, Minecraft, Sunshine and RGB (removes the older one-service widgets). It is the only custom desktop widget; keep any new one in this repo too
- `42` — RGB on/off: OpenRGB flatpak, `~/scripts/rgbctl`, `rgb-apply` user service (re-applies the state at boot); prints the `acpi_enforce_resources=lax` karg command for RAM RGB

**`kubuntu/files/` directory:**
- `bedrock.service` — systemd unit for the Bedrock Docker container
- `bedrock-backup.conf` — systemd drop-in that triggers `bedrock-backup.sh` on service stop
- `bedrock-backup.sh` — tarballs `/opt/bedrock/data/worlds`, keeps last 15 backups in `/opt/bedrock/backups`
- `bedrock.env` — runtime config for the `itzg/minecraft-bedrock-server` Docker image
- `wallpaper.jpg` — set via `plasma-apply-wallpaperimage` in step 01

**`bazzite/files/` directory:**
- `resolution-toggle.sh` — toggles DP-1 and HDMI-A-1 on/off for iPad Sunshine streaming; also writes `iSize W`/`iSize H` into `SkyrimPrefs.ini` and `Fallout4Prefs.ini` (2752x2064 entering iPad-stream mode, 2560x1440 — DP-1 native — restoring physical monitors), since SKSE/F4SE bypass the Bethesda launcher's resolution picker entirely (see below); installed to `~/scripts/`
- `resolution-toggle.desktop` — KDE desktop shortcut for the toggle script; installed to `~/Desktop/` and trusted via `gio`
- `iphone-resolution-toggle.sh` — same toggle pattern as `resolution-toggle.sh` but for iPhone Sunshine streaming (DP-3), including the same game-resolution sync (2796x1290 entering iPhone-stream mode); uses its own state file (`/tmp/iphone-stream-mode`) so it can be run independently of the iPad toggle; installed to `~/scripts/`
- `iphone-resolution-toggle.desktop` — KDE desktop shortcut for the iPhone toggle script; installed to `~/Desktop/` and trusted via `gio`
- `monitors-on-startup.sh` — force-enables DP-1/HDMI-A-1, fixes DP-1 as primary, and repositions both DP-2 (iPad) and DP-3 (iPhone) virtual displays at every login; installed to `~/scripts/`
- `monitors-on-startup.desktop` — XDG autostart entry for the above; installed to `~/.config/autostart/`
- `bedrock.service`, `bedrock-backup.conf`, `bedrock-backup.sh`, `bedrock.env` — same Minecraft assets as Kubuntu but for Podman
- `qrl-miner/qrl-miner.container` — rootless Quadlet for `ghcr.io/cole-titze/containers/qrl-miner` (XMRig, image source in the `cole-titze/containers` repo). `Exec=` overrides the image CMD to cap threads via `QRL_THREADS` (default 12 = 2 cores free on the 3700X); `$` is written `$$` so systemd doesn't expand it before the container shell does. `AutoUpdate=registry` only works because step 40 enables `podman-auto-update.timer`. Wallet and `QRL_API_TOKEN` live in `~/.config/qrl-miner/qrl-miner.env` (from `qrl-miner.env.example`; step 40 generates the token), never in the repo. The token guards XMRig's HTTP API, which sends `Access-Control-Allow-Origin: *` (without it any web page could read the stats); it's passed only when set, since an empty `--http-access-token` locks everyone out. `--tls` encrypts but does not authenticate the pool: XMRig checks no CA or hostname, only a `--tls-fingerprint` pin, and the pool's 90-day cert (for `de.qrl.herominers.com`) makes pinning impractical. Logs: `journalctl --user -u qrl-miner -f`
- `qrl-miner/qrl-minerctl.sh` — installed to `~/scripts/qrl-minerctl`: `status` (JSON: state, pause `reason`, XMRig stats from its read-only HTTP API on `127.0.0.1:18088`, sending `QRL_API_TOKEN` from the env file, which it greps and never sources, through stdin so it stays out of `ps`), `on`, `off`, `toggle`, `busy`, `watch`. Off is the flag file `~/.config/qrl-miner/disabled`, honored by the Quadlet's `ConditionPathExists=!` (Quadlet units can't be `systemctl disable`d), so it survives reboots. `watch` only restarts a miner it stopped itself (marker in `$XDG_RUNTIME_DIR`), so it never fights a manual `systemctl --user stop`. Its per-client state lives in the watcher's shell: `compute_busy` sets `BUSY_REASON` and must not be called in `$(...)`; `status`/`on` read the reason from `$XDG_RUNTIME_DIR/qrl-miner-busy`
- `qrl-miner/qrl-miner-gamewatch.service` — user service running `qrl-minerctl watch` (2 s poll). Pauses the miner immediately while busy and resumes after 30 s with nothing busy (Skyrim's SKSE/Proton launch swaps `reaper` processes with a ~5 s gap, which caused a pause→resume→pause flap without that delay). Busy = **game**: a `reaper` process (`pgrep -x`, never `-f`) whose cmdline contains `SteamLaunch` — Steam wraps every game, native and Proton, this way; Steam/Big Picture alone don't count (test without Steam with a bash script named `reaper` run as `./reaper SteamLaunch AppId=1`). **sunshine**: Sunshine unit `activating`, `active` but not listening on 47989, or became active < 3 min ago (`ActiveEnterTimestampMonotonic`, so it survives watcher restarts) — after a reboot or a hang restart a connect usually follows at once. **streaming**: `nvidia-smi` encoder session count > 0. **moonlight**: a non-loopback client has TCP entries on 47984/47989/48010 (Moonlight polls ~1/s while open; TIME-WAIT lingers 60 s) and first appeared < 3 min ago or a stream ended < 3 min ago — after that an idle client (desktop Moonlight polls even minimised; seen from the MacBook) is ignored. Stopping frees CPU/cache only; huge pages stay reserved
- `qrl-miner/90-hugepages.conf` — `/etc/sysctl.d/` drop-in reserving 1280 × 2 MiB huge pages. RandomX needs ~1184 (1168 dataset + 1 per thread); rootless XMRig uses them with no extra privileges. On a running system memory is usually too fragmented to reserve them all — the dataset then falls back to normal pages (log shows `huge pages 11%`); a reboot fixes it
- `claude-rc/claude-rc.service` — user service running `claude remote-control` in `$HOME` through `bash -lc`, so sessions get the terminal's PATH (nvm, brew, `~/.local/bin`) even at boot before login. `Restart=always` + 30 s covers the network not being up yet at boot. Needs a one-time interactive `claude` in `~` first (login + folder trust; the service has no terminal to ask on). Its stdout (connect URL, `Connected`, `Capacity: N/32`) goes to the journal: a burst at start, then quiet
- `claude-rc/claude-rcctl.sh` — installed to `~/scripts/claude-rcctl`: `status` (JSON `state` running/connecting/starting/failed/off and `sessions`, parsed from the journal of the current invocation only), `on`/`off` (`systemctl --user enable|disable --now`, so off persists across reboots), `toggle`
- `sunshine/sunshinectl.sh` — installed to `~/scripts/sunshinectl`: `status` (JSON `state` streaming/connected/ready/starting/hung/off/failed + `clients`), `on`/`off`/`restart` (start/stop now; doesn't touch start-at-login). Its client, NVENC and hang checks are copies of `qrl-minerctl`'s `moonlight_peers`/`nvenc_sessions`/`sunshine_hung`: change both together
- `bedrockctl.sh` — installed to `~/scripts/bedrockctl`: `status` (JSON `state` running/starting/stopped/failed + `players`), `on`/`off` (`systemctl start|stop --no-ask-password bedrock.service`; stopping runs the backup drop-in). The server no longer answers the RakNet unconnected ping (NetherNet only), so it reads the current invocation's journal (`SYSLOG_IDENTIFIER=bedrock` skips podman's duplicate lines; readable without sudo for `wheel`): running once `Server started.` appears, players = `Player connected:` − `Player disconnected:` lines (names are blank with online-mode off)
- `50-bedrock-control.rules` — polkit rule (`__USER__` filled in by step 23) allowing only start/stop/restart of `bedrock.service` from the user's local active session
- `services-widget/plasmoid/` — Plasma 6 widget `local.services` (installed with `kpackagetool6 -u … || -i …`): one card, a row per service from the `services` array in `main.qml` (name, ctl script, which states count as off / broken). Each row: dot, bold name, right-aligned state, icon-only on/off (+ restart for Sunshine); the QRL row adds a small hashrate · shares · uptime line. A row whose `~/scripts/<x>ctl` is missing is hidden. One accent color for every normal state (the text says which), gray when off, red when broken. Buttons call `on`/`off` matching their icon, never `toggle`, so a stale 5 s poll can't invert a click. Polls each `$HOME/scripts/<x>ctl status` every 5 s via the plasma5support `executable` engine (`$HOME` is expanded by its shell) and must `disconnectSource()` in `onNewData` or repeated identical commands never re-run. Full view unless placed in a panel (`formFactor` Horizontal/Vertical → a row of dots); `plasmawindowed` doesn't report `Planar`. Test changes with `plasmawindowed local.services` instead of restarting plasmashell (which caches QML). It replaced four one-service widgets because separate desktop widgets can't sit closer than the theme's frame margins
- Desktop widget positions: Plasma's scripting can add/remove widgets but not move them. Positions live per screen resolution in `~/.config/plasma-org.kde.plasma.desktop-appletsrc` (`ItemGeometries-<WxH>`, frame-inclusive, snapped to a 16 px grid, clamped to the widget's minimum size), edited only with plasmashell stopped
- `rgb/rgbctl.sh` — installed to `~/scripts/rgbctl`: `status` (JSON `state` on/off/failed — reads only the flag `~/.config/rgb/off` and `$XDG_RUNTIME_DIR/rgb-failed`, never the hardware, so the widget's 5 s poll doesn't probe I2C), `on`/`off`/`toggle`, `apply`. Runs the OpenRGB flatpak CLI (`flatpak run --command=openrgb org.openrgb.OpenRGB --noautoconnect`) once with a `-d N -m … -c …` group per device. Off per device = mode Off, else Static black, else Direct black (the Gigabyte RTX 4070 Ti Eagle only has Direct + effects; the X570 Aorus Elite's IT8297 has Static). On = OpenRGB profile `on` if saved in the GUI (`~/.var/app/org.openrgb.OpenRGB/config/OpenRGB/on.orp`), else Color Cycle / Spectrum Cycle / Rainbow, else blue — except devices of `Type: GPU`, which always get Direct blue: the RTX 4070 Ti Eagle (Rev 2) accepts OpenRGB's effect modes without error but ignores them (only Direct colors take), and it can't report its mode back (`-ld` always shows `[Direct]`), so verify GPU changes by eye. OpenRGB's CLI exits 0 even on `Error: Mode … not available`, so it greps for `^Error`. RAM isn't detected until `acpi_enforce_resources=lax` is set: the BIOS's ACPI claims the piix4 SMBus at 0x0B00 (`ACPI Warning: SystemIO range … conflicts with OpRegion … \GSA1.SMBI` in the kernel log) and no piix4 bus appears in `/sys/bus/i2c/devices`
- `rgb/rgb-apply.service` — user oneshot at `default.target` (boot via linger) running `rgbctl apply`, which retries detection for ~1 min; the GPU loses Direct-mode colors on power-off
- `skyrim-save-backup.sh` — tarballs Skyrim SE's Saves folder plus `Plugins.txt`/`loadorder.txt` into `~/Backups/Skyrim/skyrim-saves_<timestamp>_v<gameversion>.tar.gz`, keeps the newest 20; installed to `~/scripts/` by step `31` and called (non-fatally) at the top of `skyrim_skse_launch.sh` so every launch is backed up
- `dds-downscale.py` — makes a downscaled copy of a texture mod (e.g. 4K/8K → 2K) by dropping the top mip levels of large DDS files (no re-encode; hardlinks everything else; sources untouched); installed to `~/scripts/` by step `31` and used for the Skyrim 202X 2K copy (step 31, H.5)
- `sunshine/apps.json` — Sunshine app list template (Desktop + Steam Big Picture); step `08.1` replaces `__COVERS_DIR__` and installs it to `~/.var/app/dev.lizardbyte.app.Sunshine/config/sunshine/`. Steam is launched with `flatpak-spawn --host setsid steam steam://open/bigpicture` (Sunshine is sandboxed, Steam is on the host) and closed by the prep-cmd undo `steam://close/bigpicture` when the stream ends
- `sunshine/steam-cover.png` — 600×800 Moonlight cover for the Steam Big Picture app; the Desktop cover is generated at install time from the current Plasma wallpaper with ImageMagick
- `generate-displayid-edid.mjs` — self-contained (no npm deps) Node script that builds a virtual-display EDID with a DisplayID 1.3 Type I timing for resolution/refresh combos whose pixel clock exceeds the base EDID DTD's 655.35 MHz field limit (e.g. the iPad Pro's 2752×2064@120Hz, ~763 MHz); see the iPad streaming section in the README

**macOS step numbering:**
- `00` — Homebrew check
- `10–12` — Sunshine (Homebrew), its privacy permissions, and its firewall rule
- `20` — Screen Sharing check (the lock-screen path)

## Key conventions

- Steps must be idempotent where practical (check before installing, guard with `command -v` or `rpm -q`).
- Each step ends with `echo "<NN>-stepname complete"` for clear progress output.
- Steps that install interactive tools (e.g., Claude Code) print a follow-up instruction rather than attempting automation.
- nvm is installed via the upstream curl script; subsequent `nvm` calls in the same step require sourcing `$NVM_DIR/nvm.sh` and temporarily disabling `set -u`.
- Git identity is hardcoded in `11-gitconfig.sh` (Bazzite) / `31-gitconfig.sh` (Kubuntu) — update when adapting for a new user.
- On Bazzite, never run `kscreen-doctor output.<name>.mode.<resolution>` — it blacks out the screen on NVIDIA/Wayland. `.enable`/`.disable`/`.position.`/`.priority.` are safe. Give the `.mode.` command to the user to run themselves.
- `kscreen-doctor output.<name>.priority.<n>` sets which output is primary (lower number = higher priority, `1` = primary). It must be its own `kscreen-doctor` invocation, separate from any `.enable` in the same batch — KWin re-derives priority as part of enabling an output and silently overwrites a priority passed in the same atomic call. See `resolution-toggle.sh`.
- On Bazzite, `sudo rpm-ostree kargs` cannot be run through Claude Code's Bash tool — it needs a real TTY for the password. Give the exact command to the user to run at their own terminal.
- `~/.config/kwinoutputconfig.json`'s `"setups"` section persists a separate enabled/disabled layout per unique set of connected outputs. If physical monitors were ever disabled (e.g. via `resolution-toggle.sh`) while the DP-2 virtual display was connected, KWin saves that as the default for "these outputs connected" and silently reapplies it — including disabling physical monitors — on every future boot where DP-2 is connected, independent of whether the toggle script actually ran. See the iPad-streaming troubleshooting section in the README.
- This saved layout isn't a one-time gotcha to fix and forget: KWin overwrites it with whatever the *live* enabled/disabled state was the last time that exact set of outputs was connected. So every `resolution-toggle.sh` run that disables the physical monitors re-poisons the saved layout, and shutting down/rebooting while in that state boots back into monitors-off. `monitors-on-startup.sh` (installed by step `06`, autostarted via `~/.config/autostart/`) works around this by unconditionally forcing the physical monitors back on ~8s into every login, rather than trying to fix the saved layout itself.
- Sunshine on Bazzite is installed via Bazzite Portal as the flatpak `dev.lizardbyte.app.Sunshine` (not scripted here — GUI-only install), running as the systemd user service `app-dev.lizardbyte.app.Sunshine.service`. On KDE Wayland it captures screen/input through `xdg-desktop-portal-kde`'s RemoteDesktop portal, which re-prompts locally on every session even after a stored restore token exists — a known KWin portal quirk, not a one-off misclick. `flatpak permission-set kde-authorized <remote-desktop|screencast> dev.lizardbyte.app.Sunshine yes` (Plasma 6.3+'s pre-authorization mechanism, step `08.0`) skips the dialog outright instead of relying on the restore token. GUI equivalent: System Settings → Application Permissions → Sunshine → Remote control.
- **The QRL miner makes Sunshine hang.** With XMRig running (even at nice 19 / `CPUWeight=1` / `SCHED_IDLE`), Sunshine's XDG-portal screen capture setup hangs forever most of the time — at Sunshine startup (1 of 6 starts succeeded at 12 threads, 4 of 4 with the miner off) and on every Moonlight connect, because Sunshine re-probes encoders before each launch, *before* any `prep-cmd` runs. The log's last line is then `[portalgrab] Loaded portal restore token from disk` and ports may or may not be listening; stopping the miner afterwards does **not** unstick it, only restarting the Sunshine unit does. Cause is probably cache/memory-bandwidth contention (priority doesn't help), unconfirmed. Hence the watcher pauses mining before Sunshine needs the portal, and as a backstop restarts a Sunshine whose log has sat on that line for 8 s (stops the miner first; at most once per 5 min). A connect that arrives with Moonlight's very first poll (seen right after a reboot) can't be caught by polling, so it fails once and the retry works. No thread count is safe: Sunshine starts hung 2/5 at 4 threads (3.2 kH/s) and 1/5 even at 2 threads (1.6 kH/s), vs 13/13 with the miner off or its container frozen (`podman pause`) — it's the mining activity itself. Sunshine as a native install with KMS capture (the flatpak can't do KMS) would skip the portal and might avoid this; untested. The Sunshine unit has `StartLimitBurst=5` per 500 s — `systemctl --user reset-failed` before repeated restarts when testing
- `crh`'s (`/usr/bin/custom-resolution-helper`) Add-EDID flow only supports **one** custom EDID system-wide: it always writes the staged file to the fixed path `/usr/local/lib/firmware/edid/edid.bin` and appends a standalone `drm.edid_firmware=<connector>:edid/edid.bin` karg. `edid_firmware` is a plain kernel string parameter (`modinfo drm | grep edid`), so a second `drm.edid_firmware=` karg for a second connector doesn't merge with the first — the last one wins at boot, silently dropping the earlier connector's EDID. Adding a second virtual display's EDID (e.g. DP-3 alongside the existing DP-2 iPad EDID) must be done by hand: copy the new EDID to a distinct filename, add it to `/etc/dracut.conf.d/edid.conf`, and replace the single-connector karg with one combined comma-separated value (`drm.edid_firmware=DP-2:edid/edid.bin,DP-3:edid/edid-dp3.bin` — note the `edid/` prefix is required for both entries, since it's relative to `firmware_class.path=/usr/local/lib/firmware`) in a single `rpm-ostree kargs` call — never run `crh add-edid` again once more than one virtual display's EDID is in play. See the iPhone streaming section in the README for the full manual procedure.
- The base EDID Detailed Timing Descriptor's pixel clock field is 2 bytes in 10 kHz units — hard-capped at 655.35 MHz regardless of which monitor's EDID is used as a donor/template (this is a structural EDID format limit, not a property of any specific display). A **DisplayID extension block** is the only way past it (3-byte pixel clock field). But DisplayID *version* support is GPU/driver-dependent and not predictable from the spec: on an RTX 4070 Ti with NVIDIA driver 610.43.03, DisplayID 2.0 (Type VII timing) was read successfully by the kernel (visible via `edid-decode` against `/sys/class/drm/cardN-<connector>/edid`) but the driver never added the mode to the connector's KMS mode list — no error logged either way. DisplayID **1.3** (Type I timing — same 20-byte layout, just an older section header) worked immediately. If a DisplayID-based mode doesn't show up in `kscreen-doctor -o` after a reboot, that's the first thing to try switching, not necessarily a malformed EDID. See `generate-displayid-edid.mjs` and the iPad streaming section in the README.
- The custom EDID for a virtual display (`drm.edid_firmware=<connector>:edid/<file>` karg) is **not** baked into the initramfs by dracut/rpm-ostree despite the `/etc/dracut.conf.d/edid.conf` `install_items` entry — confirmed via `lsinitrd` showing no `edid` files present. The kernel's first firmware-load attempt for it fails early in boot (`Direct firmware load for edid/... failed with error -2`, logged every boot, harmless) because `/usr/local` (the `firmware_class.path=`) isn't mounted yet at that point; a later retry against the live, persistent file succeeds silently before the desktop session starts. This means editing `/usr/local/lib/firmware/edid/edid.bin` directly and rebooting is sufficient to pick up changes — no `rpm-ostree kargs`/initramfs rebuild dance is needed unless a *karg value itself* is changing (e.g. adding a new connector's `drm.edid_firmware` entry).
- KWin custom tile layouts (Shift+drag snap zones) live in `~/.config/kwinrc` under `[Tiling][<virtual-desktop-uuid>][<output-uuid>]`. Both UUIDs are machine-specific: the desktop ID is `[Desktops] Id_1`, and the output UUID is the 4th field of `kscreen-doctor -o`'s `Output:` line (`kscreen-doctor -j` does **not** include it). KWin only reads these at startup — `org.kde.KWin.reconfigure` doesn't reload them — so a config change needs a logout/login, or use the live Meta+T editor. Vertical layouts use `"height"` per child tile, horizontal use `"width"`. Edge-drag quick tiling (left/right halves, corner quarters, top = maximize) is fixed and ignores monitor orientation; Meta+Up/Down quick-tiles top/bottom. See step `09`.
- Skyrim SE and Fallout 4 are launched via SKSE/F4SE wrapper scripts (`~/scripts/skyrim_skse_launch.sh`, `~/scripts/fo4_f4se_launch.sh`, generated by steps `31`/`30`) that point Steam's launch options directly at `skse64_loader.exe`/`f4se_loader.exe`. This bypasses the vanilla Bethesda launcher exe entirely, so its resolution/quality picker window can never show (it only ever appeared once, before the wrapper was wired up) — `SteamDeck=0` and other handheld-detection workarounds do not fix this, since the launcher isn't being skipped by detection, it's never invoked at all. Since there's no picker to change resolution through, `resolution-toggle.sh`/`iphone-resolution-toggle.sh` instead write `iSize W`/`iSize H` directly into `SkyrimPrefs.ini`/`Fallout4Prefs.ini` to match whichever display just became active.

- LMO (Linux Mod Organizer) does not strip a top-level `data/`/`Data/` wrapper folder from mod archives, so those mods deploy to `<game>/Data/data/...` and silently never load. Check with `find "<game>/Data/data" -type l` (should be empty) after any install; flatten the staging folder (`~/LIMO/Skyrim/<id>/`) with LMO closed, redeploy, then delete the dead links LMO leaves behind (`find … -xtype l -delete`). See step `31`.
- LMO's Data deployer uses symlinks into `~/LIMO/<game>/`. Never `cp` onto a path under the game's `Data/` without checking for a symlink first (or use `cp --remove-destination`) — a plain `cp` writes through into the staging copy.
- After a Skyrim game update, the SKSE log (`.../My Games/Skyrim Special Edition/SKSE/skse64.log`) is the source of truth for which plugins load: `must be recompiled for new address library` = no build for this game version yet; `fatal error occurred while loading plugin` = the plugin threw during load. A hang with no log line after `attempting to load` in `<game>/d3dx9_42.log` is SSE Engine Fixes' preloader.

- **macOS setup runs only when the user asks.** The MacBook holds sensitive data: don't run `macos/` steps or install anything there unless the user asks in that session, and never add anything that starts automatically (no LaunchAgents/login items, no `brew services start`). GUI permission grants are always the user's.
- MacBook privacy grants: Terminal (Claude Code) and Ansible's Python get **Documents only**, never iCloud Drive or Full Disk Access. Sunshine gets only Screen Recording, Accessibility and Microphone, granted to Sunshine itself, never to Terminal. Don't write steps that widen any of this.
- macOS ships bash 3.2: no `mapfile`, `declare -A` or `${var,,}` in `macos/` scripts. Check them with `/bin/bash -n`.
- TCC privacy grants (Screen Recording, Accessibility) and Screen Sharing can't be scripted on macOS without MDM; steps open the right System Settings pane with `open "x-apple.systempreferences:..."` and explain what to switch on.
- Sunshine on macOS can't see or type into the lock screen (it lives in the user session, and the password field uses secure input). Unlocking goes through Apple's Screen Sharing (VNC, port 5900), e.g. as a VNC host in Moonbeam, then streaming starts with Sunshine. After a restart with FileVault, nothing remote works until the pre-boot password is entered.

## Post-bootstrap manual steps

**Kubuntu:**
1. Add `~/.ssh/id_ed25519.pub` to GitHub SSH keys
2. Add DHCP reservation in Pi-hole for a static IP
3. Enable auto-login in KDE System Settings > Users (Steam console experience)
4. Copy Minecraft world backups to `/opt/bedrock/data/worlds`
5. Set monitor refresh rate to max
6. Connect Moonlight to `https://localhost:47990` for initial Sunshine pairing

**Bazzite:**
1. Add `~/.ssh/id_ed25519.pub` to GitHub SSH keys
2. Copy Minecraft world backups to `/opt/bedrock/data/worlds`
3. Verify display output names: `kscreen-doctor -o` — update `OUTPUT_PRIMARY`/`OUTPUT_SECONDARY` in `~/scripts/resolution-toggle.sh` if needed
4. For iPad streaming: follow the `crh` EDID injection steps in README to create the 2752×2064 virtual display on DP-2
5. QRL miner: reboot after step 40 so all huge pages get reserved (`~/scripts/qrl-minerctl status` shows `hugepages`; both numbers should match), then right-click the desktop → Add Widgets → "Services"

**macOS:**
1. Grant Sunshine Screen & System Audio Recording, Accessibility and Microphone
2. Turn on Screen Sharing (your user only)
2b. Allow Sunshine through the firewall (step `12`); redo it and the grants after `brew upgrade sunshine`
3. Start Sunshine with `brew services run sunshine` (not from Terminal), set its login at `https://localhost:47990`, pair Moonbeam
4. In Moonbeam, add the Mac as a VNC host too, for unlocking
