#!/bin/sh
# Builds build/Jauge.app.
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.blood/bin:$PATH"
app=build/Jauge.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp limit-reset.command "$app/Contents/Resources/"
blood build -o "$app/Contents/MacOS/jauge"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>jauge</string>
    <key>CFBundleIdentifier</key><string>io.github.azawoodyy.jauge</string>
    <key>CFBundleName</key><string>Jauge</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST
codesign --force --sign - "$app"
echo "$PWD/$app"
