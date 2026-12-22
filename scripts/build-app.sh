#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CONFIG="${1:-release}"
APP_NAME="VPS 管家"
DIST="$ROOT/dist"
APP="$DIST/${APP_NAME}.app"
BIN_DIR="$APP/Contents/MacOS"
RES_DIR="$APP/Contents/Resources"
PLUGIN_DIR="$APP/Contents/PlugIns/VPSButlerWidget.appex"
WIDGET_BIN_DIR="$PLUGIN_DIR/Contents/MacOS"

cd "$ROOT"
swift build -c "$CONFIG" --product VPSButler
swift build -c "$CONFIG" --product VPSButlerWidget

BIN_PATH="$(swift build -c "$CONFIG" --product VPSButler --show-bin-path)"
rm -rf "$APP"
mkdir -p "$BIN_DIR" "$RES_DIR" "$WIDGET_BIN_DIR"
cp "$BIN_PATH/VPSButler" "$BIN_DIR/VPSButler"
cp "$BIN_PATH/VPSButlerWidget" "$WIDGET_BIN_DIR/VPSButlerWidget"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/WidgetInfo.plist" "$PLUGIN_DIR/Contents/Info.plist"
chmod +x "$BIN_DIR/VPSButler" "$WIDGET_BIN_DIR/VPSButlerWidget"

codesign --force --sign - --entitlements "$ROOT/Resources/Widget.entitlements" "$PLUGIN_DIR"
codesign --force --sign - "$APP"

echo "$APP"
