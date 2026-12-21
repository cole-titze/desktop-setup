#!/usr/bin/env bash
set -euo pipefail

echo "==> Dock: adding \"Force Quit\" to the right-click menu"

# The dock (Icons-Only Task Manager) has no option for this and its QML is
# compiled into Plasma. A user-local package with the same ID, holding the QML
# of the installed Plasma version + a small patch, is loaded instead. See CLAUDE.md.
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT_DIR/files/dock-force-quit"
ID=org.kde.plasma.icontasks
SYS_META="/usr/share/plasma/plasmoids/$ID/metadata.json"
DEST="${XDG_DATA_HOME:-$HOME/.local/share}/plasma/plasmoids/$ID"

VERSION="$(rpm -q --qf '%{VERSION}' plasma-desktop)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

echo "  Fetching the Plasma $VERSION task manager source"
curl -fsSL --retry 3 -o "$TMP/src.tar.gz" \
  "https://github.com/KDE/plasma-desktop/archive/refs/tags/v$VERSION.tar.gz"
mkdir "$TMP/src"
tar -xzf "$TMP/src.tar.gz" -C "$TMP/src" --strip-components=1 \
  "plasma-desktop-$VERSION/applets/taskmanager"
APPLET="$TMP/src/applets/taskmanager"

PKG="$TMP/pkg"
mkdir -p "$PKG/contents/config"
cp -r "$APPLET/qml" "$PKG/contents/ui"
mv "$PKG/contents/ui/config.qml" "$PKG/contents/config/config.qml"
cp "$APPLET/main.xml" "$PKG/contents/config/main.xml"
if ! (cd "$PKG/contents/ui" && GIT_CEILING_DIRECTORIES="$TMP" git apply "$SRC/force-quit-menu.patch"); then
  echo "ERROR: the patch no longer applies to Plasma $VERSION; update $SRC/force-quit-menu.patch." >&2
  echo "       Nothing was changed." >&2
  exit 1
fi

# The odd root path still finds the compiled task manager plugin (needed for
# its C++ backend), but not the QML embedded in it, which Plasma would otherwise
# prefer over this package's files.
python3 - "$SYS_META" "$PKG/metadata.json" <<'PY'
import json, sys
meta = json.load(open(sys.argv[1]))
meta["X-Plasma-RootPath"] = "../applets/org.kde.plasma.taskmanager"
json.dump(meta, open(sys.argv[2], "w"), indent=4, ensure_ascii=False)
PY
echo "$VERSION" > "$PKG/.plasma-version"

mkdir -p "$HOME/scripts" "$HOME/.config/systemd/user/plasma-plasmashell.service.d"
install -m 0755 "$SRC/force-quit.sh" "$HOME/scripts/force-quit"
install -m 0755 "$SRC/dock-guard.sh" "$HOME/scripts/dock-guard"
install -m 0644 "$SRC/plasmashell-dock-guard.conf" \
  "$HOME/.config/systemd/user/plasma-plasmashell.service.d/dock-guard.conf"

mkdir -p "$(dirname "$DEST")"
rm -rf "$DEST"
cp -r "$PKG" "$DEST"
systemctl --user daemon-reload

# Reloads the panel and desktop only; open apps and games keep running.
if [[ "${DOCK_SKIP_RESTART:-0}" != 1 ]] && systemctl --user is-active -q plasma-plasmashell; then
  systemctl --user restart plasma-plasmashell
fi

echo "Undo: rm -rf $DEST && systemctl --user restart plasma-plasmashell"
echo "43-dock-force-quit complete"
