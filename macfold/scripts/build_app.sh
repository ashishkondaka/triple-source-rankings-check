#!/bin/bash
# Builds MacFold.app into ./build.
#
#   ./scripts/build_app.sh              native architecture
#   UNIVERSAL=1 ./scripts/build_app.sh  arm64 + x86_64
set -euo pipefail

cd "$(dirname "$0")/.."

APP_NAME="MacFold"
BUILD_DIR="build"
APP_DIR="${BUILD_DIR}/${APP_NAME}.app"

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "error: MacFold builds on macOS only (AppKit + IOKit)." >&2
    exit 1
fi

echo "==> Compiling"
if [[ "${UNIVERSAL:-0}" == "1" ]]; then
    swift build -c release --arch arm64 --arch x86_64
    BINARY="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)/${APP_NAME}"
else
    swift build -c release
    BINARY="$(swift build -c release --show-bin-path)/${APP_NAME}"
fi

echo "==> Assembling ${APP_DIR}"
rm -rf "${APP_DIR}"
mkdir -p "${APP_DIR}/Contents/MacOS" "${APP_DIR}/Contents/Resources"
cp "${BINARY}" "${APP_DIR}/Contents/MacOS/${APP_NAME}"
cp Resources/Info.plist "${APP_DIR}/Contents/Info.plist"
printf 'APPL????' > "${APP_DIR}/Contents/PkgInfo"

echo "==> Ad-hoc signing"
codesign --force --sign - --timestamp=none "${APP_DIR}"

echo "Built ${APP_DIR}"
