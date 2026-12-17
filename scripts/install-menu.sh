#!/bin/sh
set -eu

source_app=$1
app="$HOME/Applications/Dev Previews Mac.app"
stage=$(mktemp -d -t devpreviews-upgrade)
/usr/bin/ditto "$source_app" "$stage/Dev Previews Mac.app"
/usr/bin/codesign --verify --deep --strict "$stage/Dev Previews Mac.app"
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
if running=$(pgrep -fx "$app/Contents/MacOS/DevPreviews"); then
    kill -TERM "$running"
fi
if [ -d "$app" ]; then
    mv "$app" "$stage/prior.app"
fi
if ! mv "$stage/Dev Previews Mac.app" "$app"; then
    if [ -d "$stage/prior.app" ]; then
        mv "$stage/prior.app" "$app"
        /usr/bin/open -g -a "$app"
    fi
    exit 1
fi

domain="gui/$(id -u)"
label=local.devpreviews.mac.menu.login
plist="$HOME/Library/LaunchAgents/$label.plist"
if [ ! -f "$plist" ]; then
    /usr/libexec/PlistBuddy -c "Add :Label string $label" \
        -c 'Add :RunAtLoad bool true' \
        -c 'Add :ProgramArguments array' \
        -c 'Add :ProgramArguments:0 string /usr/bin/open' \
        -c 'Add :ProgramArguments:1 string -g' \
        -c "Add :ProgramArguments:2 string $app" "$plist" >/dev/null
fi
/usr/bin/plutil -lint "$plist"
if ! /bin/launchctl print "$domain/$label" >/dev/null 2>&1; then
    /bin/launchctl bootstrap "$domain" "$plist"
fi
/usr/bin/open -g -a "$app"
