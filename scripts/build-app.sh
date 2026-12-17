#!/bin/sh
set -eu

project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
app="$project/build/Dev Previews Mac.app"
resources="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$resources"
cp "$project/Info.plist" "$app/Contents/Info.plist"
cp "$project/Artwork/MenuGlyph.pdf" "$resources/MenuGlyph.pdf"
cp "$project/host/github-catalog.py" "$resources/github-catalog.py"

"$project/scripts/make-icns.sh" "$project/Artwork/AppIcon.png" "$resources/DevPreviews.icns"
/usr/bin/xcrun swiftc -swift-version 6 -O -parse-as-library \
    -target "$(uname -m)-apple-macosx14.0" \
    -sdk "$(/usr/bin/xcrun --sdk macosx --show-sdk-path)" \
    "$project"/Sources/*.swift -o "$app/Contents/MacOS/DevPreviews"
/usr/bin/codesign --force --sign - "$app"
printf '%s\n' "$app"
