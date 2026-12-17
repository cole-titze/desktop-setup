#!/usr/bin/env bash
# Builds the patched native Sunshine (KWin virtual output sized to the client,
# sunshine-kwin-virtual-output.patch) and installs it to ~/.local/opt/sunshine.
# Run by step 08.0; re-run to rebuild or update (bump SUNSHINE_COMMIT, check
# the patch still applies). Builds inside the `sunshine-build` distrobox
# (Fedora, matching the host) because Bazzite's /usr is read-only; the binary
# runs on the host, where the NVIDIA driver libraries are (the container has
# none, so NVENC fails there). The one library the host lacks, miniupnpc, is
# copied into ~/.local/opt/sunshine/lib (the unit sets LD_LIBRARY_PATH).
#   build-sunshine.sh [JOBS]    default 6: 16 jobs ran out of memory (15 GB,
#                               part of it reserved as huge pages for the miner)
set -euo pipefail

SUNSHINE_COMMIT=f8e5db537bc0171be9996ea4b53c93e9eb10ccb3  # LizardByte/Sunshine master, 2026-12-09
BOX=sunshine-build
BOX_IMAGE=registry.fedoraproject.org/fedora:45
SRC="$HOME/src/Sunshine"
PREFIX="$HOME/.local/opt/sunshine"
PATCH="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/sunshine-kwin-virtual-output.patch"
JOBS="${1:-6}"

# realpath: /home is a symlink to /var/home on Bazzite; KWin's permission
# check matches the executable path Sunshine reads from /proc/self/exe.
PREFIX="$(realpath -m "$PREFIX")"

if ! distrobox list 2>/dev/null | grep -qw "$BOX"; then
  echo "  Creating distrobox $BOX ($BOX_IMAGE)"
  distrobox create --yes --name "$BOX" --image "$BOX_IMAGE"
fi

if [[ ! -d "$SRC/.git" ]]; then
  echo "  Cloning Sunshine to $SRC"
  mkdir -p "$(dirname "$SRC")"
  git clone https://github.com/LizardByte/Sunshine.git "$SRC"
fi

cd "$SRC"
if [[ -n "$(git status --porcelain --untracked-files=no)" ]]; then
  echo "ERROR: $SRC has uncommitted changes; commit or stash them first." >&2
  exit 1
fi
git fetch -q origin
# Rebuild the local branch from the pinned commit + patch every time.
git checkout -q -B local/kwin-virtual-output "$SUNSHINE_COMMIT"
git -c user.name=desktop-setup -c user.email=desktop-setup@localhost am -q "$PATCH"
git submodule update --init --recursive --depth 1 -q

echo "  Building in $BOX (this takes a while; deps + CUDA download on the first run)"
distrobox enter "$BOX" -- bash -euo pipefail -c '
  cd "$1"
  ./scripts/linux_build.sh --skip-package --skip-cleanup --step=deps
  nvcc=$(ls -d build/cuda/*/bin/nvcc 2>/dev/null | head -n1)
  [[ -n "$nvcc" ]] || { echo "CUDA compiler not found under build/cuda" >&2; exit 1; }
  # -U NPM: the cache keeps an absolute nvm path, which breaks once nvm moves
  # to a new Node version and the old one is removed.
  cmake -B build-home -G Ninja -S . -U NPM \
    -DBUILD_WERROR=ON -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$2" -DSUNSHINE_ASSETS_DIR=share/sunshine \
    -DSUNSHINE_EXECUTABLE_PATH="$2/bin/sunshine" \
    -DSUNSHINE_ENABLE_DRM=ON -DSUNSHINE_ENABLE_KWIN=ON -DSUNSHINE_ENABLE_PORTAL=ON \
    -DSUNSHINE_ENABLE_WAYLAND=ON -DSUNSHINE_ENABLE_X11=ON \
    -DBUILD_DOCS=OFF -DBUILD_TESTS=OFF \
    -DSUNSHINE_ENABLE_CUDA=ON -DCMAKE_CUDA_COMPILER:PATH="$PWD/$nvcc" -DCMAKE_CUDA_HOST_COMPILER=gcc-15 \
    -DCMAKE_C_COMPILER=gcc-15 -DCMAKE_CXX_COMPILER=g++-15
  ninja -C build-home -j "$3"
  # The install ends by trying to write a udev rule to /usr/lib, which fails
  # (not needed: the user already has /dev/uinput access); the files Sunshine
  # needs are in place by then and checked below.
  cmake --install build-home >/dev/null 2>&1 || true
  mkdir -p "$2/lib"
  cp -L /usr/lib64/libminiupnpc.so.* "$2/lib/"
' _ "$SRC" "$PREFIX" "$JOBS"

[[ -x "$PREFIX/bin/sunshine" && -d "$PREFIX/share/sunshine/shaders" ]] \
  || { echo "ERROR: install incomplete under $PREFIX" >&2; exit 1; }
if LD_LIBRARY_PATH="$PREFIX/lib" ldd "$PREFIX/bin/sunshine" | grep -q 'not found'; then
  echo "ERROR: missing host libraries:" >&2
  LD_LIBRARY_PATH="$PREFIX/lib" ldd "$PREFIX/bin/sunshine" | grep 'not found' >&2
  exit 1
fi
echo "  Installed $(git -C "$SRC" log -1 --format=%h) + patch to $PREFIX"
