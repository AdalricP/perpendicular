#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SESSION_NAME="claude-workspace"
SOCKET_NAME="perpendicular"

tmux_perp() {
    tmux -L "$SOCKET_NAME" -f "$SCRIPT_DIR/src/tmux.conf" "$@"
}

if tmux_perp has-session -t "$SESSION_NAME" 2>/dev/null; then
    echo "Session '$SESSION_NAME' already exists. Attaching..."
    tmux_perp attach-session -t "$SESSION_NAME"
    exit 0
fi

echo "Starting Claude Code workspace..."
tmux_perp new-session -s "$SESSION_NAME" -n code -d "claude"
tmux_perp attach-session -t "$SESSION_NAME"
