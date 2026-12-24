#!/bin/sh
# Builds build/Pacemark.app.
set -eu
cd "$(dirname "$0")"
export PATH="$HOME/.blood/bin:$PATH"
app=build/Pacemark.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp limit-reset.command assets/AppIcon.icns "$app/Contents/Resources/"
blood build --opt s --lto full -o "$app/Contents/MacOS/pacemark"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>pacemark</string>
    <key>CFBundleIdentifier</key><string>io.github.azawoodyy.pacemark</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleName</key><string>Pacemark</string>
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
