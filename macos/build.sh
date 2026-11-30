#!/bin/bash
set -e
cd "$(dirname "$0")"

APP_NAME="RunnerBleVerify"
BUILD_DIR="build/${APP_NAME}.app"

rm -rf "$BUILD_DIR"
mkdir -p "$BUILD_DIR/Contents/MacOS"

# Info.plist (required for Bluetooth permission dialog)
cat > "$BUILD_DIR/Contents/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>RunnerBleVerify</string>
    <key>CFBundleIdentifier</key>
    <string>com.example.runnerbleverify</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSMinimumSystemVersion</key>
    <string>12.0</string>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>需要蓝牙以接收手表数据</string>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>CFBundleExecutable</key>
    <string>RunnerBleVerify</string>
</dict>
</plist>
PLIST

# Compile
swiftc -o "$BUILD_DIR/Contents/MacOS/${APP_NAME}" \
    -framework CoreBluetooth \
    -framework Foundation \
    RunnerBleVerify.swift

echo "✓ Built: $BUILD_DIR"
echo "  Run with: open $BUILD_DIR"
echo "  Or:       $BUILD_DIR/Contents/MacOS/${APP_NAME}"
