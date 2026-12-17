#!/bin/sh
set -eu
umask 077
project=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
support="$HOME/Library/Application Support/Dev Previews Mac"
base="$support/Backup"
cloud="$HOME/Library/Mobile Documents/com~apple~CloudDocs/Dev Previews Mac Backups"
role=$1
case "$role" in
    backup) key=recipient.txt; watch="$support/projects.json" ;;
    archive) key=recovery.key; watch="$cloud" ;;
    *) echo "Expected backup or archive" >&2; exit 2 ;;
esac
test -s "$base/$key" && test -d "$cloud" || { echo "Missing key or iCloud folder" >&2; exit 1; }
test -x /opt/homebrew/bin/python3
test -x /opt/homebrew/bin/age
domain="gui/$(id -u)"
label="local.devpreviews.mac.registry.$role"
plist="$HOME/Library/LaunchAgents/$label.plist"
log="$HOME/Library/Logs/DevPreviewsMac/registry-$role.log"
mkdir -p "$HOME/Library/LaunchAgents" "$(dirname "$log")"
install -m 700 "$project/host/registry-backup.py" "$base/registry-backup.py"
temp=$(mktemp "$HOME/Library/LaunchAgents/.registry.XXXXXX")
trap 'rm -f "$temp"' EXIT
plutil -create xml1 "$temp"
plutil -insert Label -string "$label" "$temp"
plutil -insert ProgramArguments -json '[]' "$temp"
plutil -insert ProgramArguments.0 -string "$base/registry-backup.py" "$temp"
plutil -insert ProgramArguments.1 -string "$role" "$temp"
plutil -insert WatchPaths -json '[]' "$temp"
plutil -insert WatchPaths.0 -string "$watch" "$temp"
plutil -insert RunAtLoad -bool true "$temp"
plutil -insert StartInterval -integer 3600 "$temp"
plutil -insert ThrottleInterval -integer 15 "$temp"
plutil -insert StandardOutPath -string "$log" "$temp"
plutil -insert StandardErrorPath -string "$log" "$temp"
plutil -lint "$temp"
if launchctl print "$domain/$label" >/dev/null 2>&1; then
    launchctl bootout "$domain/$label"
fi
mv "$temp" "$plist"
launchctl bootstrap "$domain" "$plist"
