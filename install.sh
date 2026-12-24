#!/bin/sh
# Builds Jauge, puts it in Applications, and opens it now and with each session.
# `./install.sh --remove` undoes it.
set -eu
cd "$(dirname "$0")"
app=/Applications/Jauge.app
bin="$app/Contents/MacOS/jauge"
if [ "${1:-}" = --remove ]; then
    [ ! -x "$bin" ] || "$bin" --at-login off || true
    pkill -x jauge || true
    rm -rf "$app"
    exit
fi
./build.sh
pkill -x jauge || true
rm -rf "$app"
ditto build/Jauge.app "$app"
"$bin" --at-login on || echo "Add Jauge by hand in System Settings > General > Login Items." >&2
open "$app"
