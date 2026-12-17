#!/bin/sh
set -eu

project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
support="$HOME/Library/Application Support/Dev Previews Mac"
menu="$HOME/Applications/Dev Previews Mac.app/Contents/MacOS/DevPreviews"
label=local.devpreviews.mac.index
domain="gui/$(id -u)"
plist="$HOME/Library/LaunchAgents/$label.plist"
logs="$HOME/Library/Logs/DevPreviewsMac"

"$menu" --mobile-status >/dev/null
mkdir -p "$support" "$logs" "$HOME/Library/LaunchAgents"
artwork=$(mktemp "$support/.bookmark-icon.XXXXXX")
temp=
trap '[ -z "$temp" ] || [ ! -f "$temp" ] || /bin/unlink "$temp"; /bin/unlink "$artwork"' EXIT
/usr/bin/xcrun swift "$project/scripts/draw-bookmark-icon.swift" "$project/Artwork/MenuGlyph.pdf" "$artwork"
/usr/bin/sips -z 32 32 "$artwork" --out "$support/favicon.png" >/dev/null
/usr/bin/sips -s format ico "$support/favicon.png" --out "$support/favicon.ico" >/dev/null
/usr/bin/sips -z 180 180 "$artwork" --out "$support/apple-touch-icon.png" >/dev/null
for size in 120 152 167; do
    /usr/bin/sips -z "$size" "$size" "$artwork" --out "$support/apple-touch-icon-${size}x${size}.png" >/dev/null
done
/usr/bin/install -m 755 "$project/host/preview-index" "$support/preview-index"
/usr/bin/install -m 644 "$project/host/preview-index.html" "$support/preview-index.html"

if [ ! -f "$plist" ]; then
    temp=$(mktemp "$HOME/Library/LaunchAgents/.devpreviews-index.XXXXXX")
    /usr/bin/plutil -create xml1 "$temp"
    /usr/bin/plutil -insert Label -string "$label" "$temp"
    /usr/bin/plutil -insert ProgramArguments -json '[]' "$temp"
    /usr/bin/plutil -insert ProgramArguments.0 -string "$support/preview-index" "$temp"
    /usr/bin/plutil -insert RunAtLoad -bool true "$temp"
    /usr/bin/plutil -insert KeepAlive -bool true "$temp"
    /usr/bin/plutil -insert StandardOutPath -string "$logs/index.log" "$temp"
    /usr/bin/plutil -insert StandardErrorPath -string "$logs/index.log" "$temp"
    /usr/bin/plutil -lint "$temp"
    mv "$temp" "$plist"
fi

if /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
    /bin/launchctl kickstart -k "$domain/$label"
else
    /bin/launchctl bootstrap "$domain" "$plist"
fi
