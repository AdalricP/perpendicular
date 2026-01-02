#!/bin/bash

source "$AGENT_ENV_DIR/.agent_context" 2>/dev/null || true

get_directory() {
    local max_depth="${1:-3}"

    git ls-tree -r --name-only HEAD | while read -r path; do
        depth=$(echo "$path" | tr -cd '/' | wc -c)
        if [ $depth -le $max_depth ]; then
            prefix=""
            for ((i=0; i<depth; i++)); do prefix+="-"; done
            echo "${prefix}/${path}"
        fi
    done | sort -u
}

download_file() {
    local file_path="$1"
    local filename=$(basename "$file_path")

    if [ ! -f "$file_path" ]; then
        echo "Error: File '$file_path' not found"
        return 1
    fi

    cp "$file_path" "$AGENT_ENV_DIR/$filename"
    chmod +w "$AGENT_ENV_DIR/$filename"

    echo "$file_path" >> "$AGENT_ENV_DIR/.file_map"

    local relative_path="${file_path#./}"
    local dir_part=$(dirname "$relative_path")

    if [ "$dir_part" != "." ]; then
        mkdir -p "$dir_part"
        git sparse-checkout add "$dir_part"
    fi
    git sparse-checkout add "$relative_path"

    echo "Downloaded: $filename -> $AGENT_ENV_DIR/$filename"
    echo "Original path: $relative_path"
}

upload() {
    local msg="${1:-Update from agent_$AGENT_ID}"

    if [ -f "$AGENT_ENV_DIR/.file_map" ]; then
        while IFS= read -r original_path; do
            [ -z "$original_path" ] && continue
            local filename=$(basename "$original_path")
            if [ -f "$AGENT_ENV_DIR/$filename" ]; then
                cp "$AGENT_ENV_DIR/$filename" "$original_path"
                echo "Synced: $filename -> $original_path"
            fi
        done < "$AGENT_ENV_DIR/.file_map"
    fi

    git add -A

    if [ -n "$(git status --porcelain)" ]; then
        git commit -m "$msg" && git push origin "agent_$AGENT_ID"
        echo "Changes pushed to branch: agent_$AGENT_ID"
    else
        echo "No changes to upload"
    fi
}

spawn_agent() {
    local agent_type="${1:-worker}"

    if [ "$ADMIN_MODE" != "true" ]; then
        echo "Error: Only admin agents can spawn new agents"
        return 1
    fi

    case "$agent_type" in
        admin|worker|memory|monitor)
            ;;
        *)
            echo "Error: Invalid agent type '$agent_type'"
            return 1
            ;;
    esac

    local script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/.."
    local session_name="perpendicular-admin"

    # Create new window for the agent
    tmux -L perpendicular new-window -n "agent_$agent_type" -t "$session_name" "source ~/.nvm/nvm.sh && nvm use default && cd '$script_dir' && ./perp $agent_type"

    echo "Spawned $agent_type agent in tmux session: $session_name"
}

send_message() {
    local target_agent_id="$1"
    shift
    local message="$*"

    if [ -z "$target_agent_id" ] || [ -z "$message" ]; then
        echo "Usage: send_message <agent_id> <message>"
        return 1
    fi

    local session_name="perpendicular-admin"

    # Find the pane containing the target agent
    local target_pane=$(tmux -L perpendicular list-panes -t "$session_name" -F "#{pane_index} #{pane_current_command}" | grep -i "agent_$target_agent_id\|claude" | head -1 | cut -d' ' -f1)

    if [ -z "$target_pane" ]; then
        echo "Error: Could not find agent_$target_agent_id in session"
        return 1
    fi

    # Type the message (separate command)
    tmux -L perpendicular send-keys -t "$session_name:$target_pane" "$message"

    # Press enter (separate command - CRITICAL for agent communication)
    tmux -L perpendicular send-keys -t "$session_name:$target_pane" Enter

    echo "Message sent to agent_$target_agent_id"
}

list_agents() {
    local session_name="perpendicular-admin"

    echo "Active agents in session '$session_name':"
    tmux -L perpendicular list-windows -t "$session_name" -F "#{window_index} #{window_name}"
}

check_status() {
    local session_name="perpendicular-admin"

    echo "=== Agent Swarm Status ==="
    echo ""
    echo "Session: $session_name"
    echo ""

    # List all windows/agents
    local windows=$(tmux -L perpendicular list-windows -t "$session_name" -F "#{window_index} #{window_name} #{window_active}" 2>/dev/null)

    if [ -z "$windows" ]; then
        echo "No active agents found"
        return 1
    fi

    echo "Active Agents:"
    echo "$windows" | while read -r idx name active; do
        local status="[idle]"
        [ "$active" = "1" ] && status="[active]"
        echo "  $idx. $name $status"
    done

    echo ""
    echo "Git Worktrees:"
    git worktree list | grep "agent_"
}

query_context() {
    local query="$*"

    if [ -z "$query" ]; then
        echo "Usage: query_context <search_query>"
        return 1
    fi

    echo "Querying shared knowledge graph for: $query"
    echo "(Requires context7 MCP to be configured)"
    echo ""
    echo "Use the MCP tools in Claude to query context7:"
    echo "  - Search the knowledge base"
    echo "  - Retrieve relevant context"
    echo "  - Get project-specific information"
}

get_agent_info() {
    echo "=== Current Agent Info ==="
    echo "Agent ID: ${AGENT_ID:-unknown}"
    echo "Agent Type: ${AGENT_TYPE:-unknown}"
    echo "Agent Dir: ${AGENT_DIR:-unknown}"
    echo "Environment Dir: ${AGENT_ENV_DIR:-unknown}"
    echo ""
    echo "Modes:"
    echo "  Admin:  ${ADMIN_MODE:-false}"
    echo "  Worker: ${WORKER_MODE:-false}"
    echo "  Memory: ${MEMORY_MODE:-false}"
    echo "  Monitor: ${MONITOR_MODE:-false}"
}
