#!/bin/sh
set -eu

project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
app="$project/build/Dev Previews Host.app"
resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$resources"
cp "$project/host/RunnerInfo.plist" "$app/Contents/Info.plist"
"$project/scripts/make-icns.sh" "$project/Artwork/HostIcon.png" "$resources/DevPreviewsHost.icns"
/usr/bin/xcrun swiftc -swift-version 6 -O -parse-as-library \
    -target "$(uname -m)-apple-macosx14.0" \
    -sdk "$(/usr/bin/xcrun --sdk macosx --show-sdk-path)" \
    "$project/host/Runner.swift" -o "$app/Contents/MacOS/DevPreviewsHost"
/usr/bin/codesign --force --sign - "$app"
printf '%s\n' "$app"
