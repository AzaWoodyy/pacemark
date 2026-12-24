#!/bin/sh
# Opened by Pacemark: Claude Code's own reset dialog, which asks before it uses anything.
cd "$HOME" || exit 1
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin"
exec claude "/limit-reset"
