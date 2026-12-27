#!/bin/zsh
set -eu
cd "${0:A:h}/.."
dir="Canon AirScan.app/Contents"
mkdir -p "$dir/MacOS" "$dir/Resources"
swiftc -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$TMPDIR/CanonStudioCache" -parse-as-library AirScan/Menu.swift -o "$dir/MacOS/CanonAirScan"
swiftc -target "$(uname -m)-apple-macosx14.0" -module-cache-path "$TMPDIR/CanonStudioCache" AirScan/Region.swift -o "$dir/MacOS/Region"
cp AirScan/Info.plist "$dir/"
cp Scanner/{scan.py,airscan.py,LICENSE-CHMP.txt} Studio.icns "$dir/Resources/"
rm -f "$dir/Resources/printer.local"
cp LICENSE "$dir/Resources/"
codesign --force --sign - "$dir/MacOS/Region"
codesign --force --sign - "Canon AirScan.app"
codesign --verify --deep "Canon AirScan.app"
