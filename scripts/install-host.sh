#!/bin/sh
set -eu
umask 077
root=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
support="$HOME/Library/Application Support/Dev Previews Mac"
test -x /opt/homebrew/bin/python3 || { echo "Install Python 3 with Homebrew first." >&2; exit 1; }
test -x "$root/host/previewctl"
app="Dev Previews Host.app"
codesign --verify --deep --strict "$root/build/$app"
mkdir -p "$support"
if [ -e "$support/$app" ] || [ -e "$support/previewctl" ]; then
    echo "Host already installed. Stop managed projects and move the old helper and app aside first." >&2
    exit 1
fi
ditto "$root/build/$app" "$support/$app"
install -m 700 "$root/host/previewctl" "$support/previewctl"
if [ ! -e "$support/projects.json" ]; then
    printf '[]\n' > "$support/projects.json"
fi
echo "Host installed. Edit $support/projects.json to register your first project."
