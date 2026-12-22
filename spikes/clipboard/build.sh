#!/bin/bash
# Spike for #4167, never merged. Builds the probes into $1 as
# bundles. $2 suffixes ClipProbe's bundle id, so each read run can
# start from a pasteboard identity macOS has never seen.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=${1:?output folder}
suffix=${2:-1}
mkdir -p "$out"

bundle() { # name id uielement
    local app="$out/$1.app"
    mkdir -p "$app/Contents/MacOS"
    cat > "$app/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
 "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>$2</string>
<key>CFBundleName</key><string>$1</string>
<key>CFBundleExecutable</key><string>$1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><$3/>
</dict></plist>
EOF
    swiftc -O "$here/$1.swift" -o "$app/Contents/MacOS/$1"
    codesign -s - -f "$app" >/dev/null 2>&1
}

bundle ClipProbe "dev.kiwicanopy.spike.clipprobe$suffix" true
bundle PasteTarget dev.kiwicanopy.spike.pastetarget false
swiftc -O "$here/Keeper.swift" -o "$out/keeper"
echo "built into $out (clipprobe$suffix)"
