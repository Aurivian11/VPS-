#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${1:-release}"
APP_NAME="VPS 管家"
DIST="$ROOT/dist"
APP="$DIST/${APP_NAME}.app"
BIN_DIR="$APP/Contents/MacOS"
RES_DIR="$APP/Contents/Resources"

cd "$ROOT"
swift build -c "$CONFIG" --product VPSButler

BIN_PATH="$(swift build -c "$CONFIG" --product VPSButler --show-bin-path)/VPSButler"
rm -rf "$APP"
mkdir -p "$BIN_DIR" "$RES_DIR"
cp "$BIN_PATH" "$BIN_DIR/VPSButler"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
chmod +x "$BIN_DIR/VPSButler"

echo "$APP"
