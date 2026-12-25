#!/bin/sh
# Builds Pacemark, puts it in Applications, and opens it now and with each session.
# `./install.sh --remove` undoes it.
set -eu
cd "$(dirname "$0")"
app=/Applications/Pacemark.app
bin="$app/Contents/MacOS/pacemark"
if [ "${1:-}" = --remove ]; then
    [ ! -x "$bin" ] || "$bin" --at-login off || true
    pkill -x pacemark || true
    rm -rf "$app" "$HOME/Library/Application Support/Pacemark"
    exit
fi
./build.sh
pkill -x pacemark || true
rm -rf "$app"
ditto build/Pacemark.app "$app"
"$bin" --at-login on || echo "Add Pacemark by hand in System Settings > General > Login Items." >&2
open "$app"
