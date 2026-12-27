#!/bin/sh
# Builds claudemonit.app, installs it with the status line hook, and opens it.
#
#   scripts/install.sh              install to ~/Applications
#   APP_DIR=/Applications scripts/install.sh
set -eu

cd "$(dirname "$0")/.."
app_dir=${APP_DIR:-"$HOME/Applications"}
app="$app_dir/claudemonit.app"
support="$HOME/Library/Application Support/claudemonit"
settings="$HOME/.claude/settings.json"

swift build -c release
binary="$(swift build -c release --show-bin-path)/claudemonit"

# -a: when run by the app's rebuild button, the app is this script's parent, and
# pkill and pgrep skip their parents without it.
pkill -a -x claudemonit || true
# Wait for it to exit, or `open` would only reactivate the old one.
while pgrep -a -x claudemonit >/dev/null; do sleep 0.2; done
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$binary" "$app/Contents/MacOS/claudemonit"
# The icon is made from your mascot image, if you have one.
work=$(mktemp -d)
"$binary" --write-iconset "$work/AppIcon.iconset"
mkdir -p "$app/Contents/Resources"
iconutil -c icns -o "$app/Contents/Resources/AppIcon.icns" "$work/AppIcon.iconset"
rm -rf "$work"
cat >"$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>local.claudemonit</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleName</key><string>claudemonit</string>
  <key>CFBundleExecutable</key><string>claudemonit</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST
# Lets the app's "Rebuild & relaunch" button find this folder.
plutil -insert ClaudemonitSource -string "$PWD" "$app/Contents/Info.plist"
# An ad-hoc signature: enough to run on the machine that built it.
codesign --force --sign - "$app"

mkdir -p "$support"
install -m 755 scripts/statusline.sh "$support/statusline.sh"

# Add the status line hook, leaving any status line you already have alone.
python3 -I - "$settings" "$support/settings.backup.json" <<'PY'
import json, os, shutil, sys

path, backup = sys.argv[1:]
command = '"$HOME/Library/Application Support/claudemonit/statusline.sh"'
settings = {}
if os.path.exists(path):
    with open(path) as file:
        settings = json.load(file)
current = settings.get("statusLine")
if current is None:
    if os.path.exists(path):
        shutil.copyfile(path, backup)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    settings["statusLine"] = {"type": "command", "command": command}
    with open(path, "w") as file:
        file.write(json.dumps(settings, indent=2) + "\n")
    print("Added the status line hook to", path)
elif current.get("command") != command:
    print("You already have a status line, so it was not changed.")
    print("For live limits, have it also pipe its input to", command)
PY

# Nudges Finder to reread the icon.
touch "$app"
open "$app"
echo "Installed $app"
