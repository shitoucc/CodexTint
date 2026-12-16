#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/CodexTint.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
node --check Resources/enhancer.mjs
cp Info.plist "$app/Contents/"
cp Resources/{mocha.css,enhancer.mjs,CodexTint.icns} THIRD_PARTY_NOTICES.md LICENSE "$app/Contents/Resources/"
xcrun swiftc -target arm64-apple-macos14.0 -O -module-cache-path build/module-cache main.swift -o "$app/Contents/MacOS/CodexTint"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
echo "已构建 $app"
