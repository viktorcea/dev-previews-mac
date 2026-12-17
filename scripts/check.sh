#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
for script in scripts/*.sh; do sh -n "$script"; done
plutil -lint Info.plist host/RunnerInfo.plist
python3 Tests/host.py
python3 Tests/providers.py
python3 Tests/backups.py
./scripts/build-app.sh
./scripts/build-host.sh
for app in 'build/Dev Previews Mac.app' 'build/Dev Previews Host.app'; do
    codesign --verify --deep --strict "$app"
done
echo "Both app signatures verified."
