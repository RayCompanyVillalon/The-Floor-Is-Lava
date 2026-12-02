#!/usr/bin/env bash
# Launch "The Floor Is Lava" with Godot 4.7.2+
# Usage:  ./run.sh            (play)
#         GODOT=/path/to/godot ./run.sh
set -e
DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [ -n "$GODOT" ]; then
  BIN="$GODOT"
elif command -v godot >/dev/null 2>&1; then
  BIN="godot"
elif [ -x "$HOME/Downloads/Godot_v4.7.2-stable_linux.x86_64" ]; then
  BIN="$HOME/Downloads/Godot_v4.7.2-stable_linux.x86_64"
elif [ -x "/tmp/godot-editor/Godot_v4.7.2-stable_linux.x86_64" ]; then
  BIN="/tmp/godot-editor/Godot_v4.7.2-stable_linux.x86_64"
else
  echo "Godot 4.7.2+ not found."
  echo "Install it, or run:  GODOT=/path/to/godot ./run.sh"
  exit 1
fi

echo "Using: $BIN"
exec "$BIN" --path "$DIR" "$@"