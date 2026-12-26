#!/usr/bin/env python3
"""Build a LMO-ready mod zip that frees D-pad down on a gamepad in Skyrim SE.

Vanilla controlmap.txt binds Favorites to both D-pad up and down
(0x0001,0x0002), so a SkyUI favorite group bound to D-pad down also opens the
Favorites menu. This reads the game's own controlmap.txt from
"Skyrim - Interface.bsa", changes only that one line to D-pad up (0x0001) and
writes interface/controls/pc/controlmap.txt into a zip to install with LMO.
The file is generated from the installed game, not kept in the repo, because
it's Bethesda's.

Usage: skyrim-controlmap-favorites-up.py [OUT.zip]
Default OUT: ~/Documents/Mods/Skyrim/Controlmap - Favorites on D-pad up only (LIMO).zip"""
import os, struct, sys, zipfile

GAME = os.path.expanduser(
    "~/.local/share/Steam/steamapps/common/Skyrim Special Edition/Data")
BSA = os.path.join(GAME, "Skyrim - Interface.bsa")
WANT = "interface\\controls\\pc\\controlmap.txt"
OLD = b"Favorites\t\t\t0x10\t\t\t\t0xff\t0x0001,0x0002"
NEW = b"Favorites\t\t\t0x10\t\t\t\t0xff\t0x0001"
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.expanduser(
    "~/Documents/Mods/Skyrim/Controlmap - Favorites on D-pad up only (LIMO).zip")


def read_from_bsa(path, want):
    """Return one file's bytes from an SSE (v105) BSA, or exit if compressed."""
    with open(path, "rb") as f:
        magic, ver, _, flags, nfolders, _, _, names_len, _ = struct.unpack(
            "<4sIIIIIIIH", f.read(34))
        f.read(2)
        if magic != b"BSA\0" or ver != 105:
            sys.exit(f"{path}: not an SSE BSA (magic {magic!r}, version {ver})")
        compressed, embed_names = bool(flags & 0x4), bool(flags & 0x100)
        counts = [struct.unpack("<QIIQ", f.read(24))[1] for _ in range(nfolders)]
        records = []
        for count in counts:
            folder = f.read(f.read(1)[0])[:-1].decode()
            for _ in range(count):
                _, size, offset = struct.unpack("<QII", f.read(16))
                records.append((folder, size, offset))
        names = f.read(names_len).split(b"\0")
        for (folder, size, offset), name in zip(records, names):
            if f"{folder}\\{name.decode()}".lower() != want:
                continue
            if compressed ^ bool(size & 0x40000000):
                sys.exit(f"{want} is compressed in {path}; this script only reads "
                         "uncompressed files (it was uncompressed in 1.7.104)")
            size &= 0x3FFFFFFF
            f.seek(offset)
            if embed_names:
                skip = f.read(1)[0]
                f.read(skip)
                size -= skip + 1
            return f.read(size)
    sys.exit(f"{want} not found in {path}")


data = read_from_bsa(BSA, WANT)
if data.count(OLD) != 1:
    sys.exit("Favorites line not found as expected (game update changed "
             "controlmap.txt?); nothing written")
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with zipfile.ZipFile(OUT, "w", zipfile.ZIP_DEFLATED) as z:
    z.writestr("interface/controls/pc/controlmap.txt", data.replace(OLD, NEW))
print(f"Wrote {OUT}")
