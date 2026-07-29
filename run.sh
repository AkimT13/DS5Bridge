#!/bin/bash
set -e
swift build
APP=".build/debug/DS5Bridge.app"
mkdir -p "$APP/Contents/MacOS"
cp .build/debug/DS5Bridge "$APP/Contents/MacOS/"
cp DS5BridgeApp/Info.plist "$APP/Contents/Info.plist"
open "$APP"
