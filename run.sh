#!/bin/bash
set -e
swift build
APP=".build/debug/DS5Bridge.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
cp .build/debug/DS5Bridge "$APP/Contents/MacOS/"
cp DS5BridgeApp/Info.plist "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
open "$APP"
