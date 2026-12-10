#!/bin/bash
# Force the physical monitors on, DP-1 primary, at every login. KWin saves an
# enabled/disabled layout per set of connected outputs and reapplies it at
# boot, so a layout saved with the monitors off (e.g. a stream's virtual
# output still being torn down at shutdown) could boot to black screens.
# This runs unconditionally on every session start as a safety net.
export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-$(basename "$(ls -d /run/user/$(id -u)/wayland-[0-9] 2>/dev/null | head -n1)")}"
export XDG_RUNTIME_DIR="/run/user/$(id -u)"

OUTPUT_PRIMARY="DP-1"
OUTPUT_SECONDARY="HDMI-A-1"

# Give KWin time to enumerate outputs and apply its own saved config first,
# so we're overriding it rather than racing it.
sleep 8

kscreen-doctor output.$OUTPUT_PRIMARY.enable output.$OUTPUT_SECONDARY.enable
# priority must be its own call: KWin re-derives it while enabling outputs.
kscreen-doctor output.$OUTPUT_PRIMARY.priority.1 \
               output.$OUTPUT_SECONDARY.priority.2
kscreen-doctor output.$OUTPUT_PRIMARY.position.0,0 \
               output.$OUTPUT_SECONDARY.position.1707,0
