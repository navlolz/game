#!/usr/bin/env bash
# Builds itch.io-ready zips for Web, Windows, Linux and macOS into export/itch/.
#
#   GODOT=/path/to/godot4.3 tools/build_release.sh
#
# Needs Godot 4.3 with its export templates installed (Editor > Manage Export Templates).
set -euo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
OUT=export/itch
rm -rf export
mkdir -p export/web export/windows export/linux export/macos "$OUT"
touch export/.gdignore  # keep Godot from importing the build output

"$GODOT" --headless --path . --import >/dev/null 2>&1 || true

build() { # preset, path
	echo "== $1"
	"$GODOT" --headless --path . --export-release "$1" "$2" 2>&1 | grep -E "ERROR|error:" | grep -v 'Parameter "m"' || true
	[ -e "$2" ] || { echo "Export failed: $1"; exit 1; }
}

build "Web" export/web/index.html
build "Windows Desktop" export/windows/AquariumShopSimulator.exe
build "Linux" export/linux/AquariumShopSimulator.x86_64
build "macOS" export/macos/AquariumShopSimulator.zip

# itch.io plays the web build from a zip with index.html at its root.
(cd export/web && zip -qr "../../$OUT/aquarium-shop-simulator-web.zip" .)
(cd export/windows && zip -qr "../../$OUT/aquarium-shop-simulator-windows.zip" .)
chmod +x export/linux/AquariumShopSimulator.x86_64
(cd export/linux && zip -qr "../../$OUT/aquarium-shop-simulator-linux.zip" .)
cp export/macos/AquariumShopSimulator.zip "$OUT/aquarium-shop-simulator-macos.zip"

echo
ls -lh "$OUT"
