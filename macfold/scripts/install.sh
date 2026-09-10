#!/bin/bash
# Installs the built app into /Applications and launches it.
set -euo pipefail

cd "$(dirname "$0")/.."

APP="build/MacFold.app"
DEST="/Applications/MacFold.app"

if [[ ! -d "${APP}" ]]; then
    echo "error: ${APP} not found — run ./scripts/build_app.sh first." >&2
    exit 1
fi

echo "==> Stopping any running copy"
pkill -x MacFold || true

echo "==> Installing to ${DEST}"
rm -rf "${DEST}"
cp -R "${APP}" "${DEST}"

echo "==> Launching"
open "${DEST}"
echo "MacFold is in the menu bar. Turn on 'Open at login' there to make it stick."
