#!/bin/zsh
set -eu
cd "${0:A:h}/.."
dir="Canon AirScan.app/Contents"
mkdir -p "$dir/MacOS" "$dir/Resources"
swiftc -module-cache-path "$TMPDIR/CanonStudioCache" -parse-as-library AirScan/Menu.swift -o "$dir/MacOS/CanonAirScan"
swiftc -module-cache-path "$TMPDIR/CanonStudioCache" AirScan/Region.swift -o "$dir/MacOS/Region"
cp AirScan/Info.plist "$dir/"
cp Scanner/{scan.py,airscan.py,LICENSE-CHMP.txt} Studio.icns "$dir/Resources/"
if [[ -f printer.local ]]; then cp printer.local "$dir/Resources/"; fi
codesign --force --sign - "$dir/MacOS/Region"
codesign --force --sign - "Canon AirScan.app"
codesign --verify --deep "Canon AirScan.app"
