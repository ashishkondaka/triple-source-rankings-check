#!/bin/bash
# Removes the app, its login item and its preferences.
set -euo pipefail

pkill -x MacFold || true
rm -rf /Applications/MacFold.app
rm -f "${HOME}/Library/LaunchAgents/com.macfold.MacFold.plist"
launchctl bootout "gui/$(id -u)/com.macfold.MacFold" 2>/dev/null || true
defaults delete com.macfold.MacFold 2>/dev/null || true
echo "MacFold removed."
