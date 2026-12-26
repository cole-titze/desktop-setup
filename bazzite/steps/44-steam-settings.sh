#!/usr/bin/env bash
set -euo pipefail

# Steam keeps its settings in ~/.local/share/Steam (config/, userdata/*/config/),
# not in your Steam account, so a reinstall that wipes the home folder loses them.
# They can't be set from a script while Steam runs (it overwrites its files), so
# this step only prints the checklist. Keep it in sync with the README.

echo "==> Steam settings to set by hand (desktop Steam window: Steam -> Settings)"
cat <<'LIST'

  Settings (desktop window; Big Picture hides some of these)
    [ ] In Game -> Overlay Performance Monitor: a corner, lowest level = fps only
        (higher levels add CPU/GPU/RAM use: shows whether RAM or the GPU limits a game)
    [ ] Downloads -> Allow downloads during gameplay: off
    [ ] Downloads -> Shader Pre-Caching: on, plus "Allow background processing of
        Vulkan shaders" (fewer "Processing Vulkan shaders" waits at launch; Skip on
        that screen is always safe)
    [ ] Compatibility -> Enable Steam Play for all other titles: on

  Per game (right-click -> Properties -> Compatibility)
    [ ] Skyrim Special Edition: GE-Proton9-27 exactly, not GE-Proton Latest
        (ENB black-screens/crashes otherwise; see step 33)
    [ ] Fallout 4: Proton-GE Latest (see step 30)

  Per game (Properties -> Controller -> Edit layout; PS5 pad)
    [ ] Skyrim Special Edition, Trackpads: touchpad split into halves, keys for
        the SkyUI favorite groups (step 31, H.3):
          left click [   left touch ;   right click ]   right touch '
        (left click = Group 3, right click = Group 4; keys confirmed in the
        console 12-26, binding them needs the gamepad off: see step 31, H.3)
        Plain keys only: numpad keys arrive as Insert/arrows with Num Lock off,
        and Insert is ENB's screenshot key. A click also sends its half's touch
        key. Editing the file instead (Steam fully closed, or it reverts it):
        Steam Controller Configs/<id>/config/489830/controller_ps5.vdf, bindings
        "key_press LEFT_BRACKET|SEMICOLON|RIGHT_BRACKET|SINGLE_QUOTE, , "

  If a game's fps overlay doesn't show, use MangoHud instead (Properties ->
  Launch Options): MANGOHUD_CONFIG=fps_only mangohud %command%

LIST
echo "44-steam-settings complete"
