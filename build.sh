#!/bin/zsh
set -eu
cd "${0:A:h}"
./AirScan/build.sh
app="Canon Studio.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources"
swiftc -module-cache-path "$TMPDIR/CanonStudioCache" Core.swift PageRenderer.swift Preview.swift ScanEngine.swift ScanPanel.swift Studio.swift -o "$app/MacOS/CanonStudio"
cp Scanner/scan.py Scanner/LICENSE-CHMP.txt "$app/Resources/"
cp printer.local "$app/Resources/"
cp Info.plist "$app/"
if [[ -f Studio.icns ]]; then cp Studio.icns "$app/Resources/"; fi
codesign --force --sign - "Canon Studio.app"
codesign --verify "Canon Studio.app"
