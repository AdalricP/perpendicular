#!/bin/bash
# Unit tests for agent_tools.sh

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TEST_DIR="/tmp/perpendicular_test_$$"

# Test counters
TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Setup test environment
setup() {
    mkdir -p "$TEST_DIR"
    cd "$TEST_DIR"
    git init -q
    git config user.email "test@test.com"
    git config user.name "Test User"

    # Create test file structure
    mkdir -p src test_dir
    echo "test content" > src/test.c
    echo "more content" > test_dir/test.txt

    git add -A
    git commit -m "Initial commit" -q

    # Setup agent environment
    export AGENT_ID="test_1"
    export AGENT_TYPE="worker"
    export AGENT_DIR="$TEST_DIR"
    export AGENT_ENV_DIR="$TEST_DIR/__agent_environment"
    export ADMIN_MODE="false"
    export WORKER_MODE="true"
    export MEMORY_MODE="false"
    export MONITOR_MODE="false"

    mkdir -p "$AGENT_ENV_DIR"

    # Create agent context file first
    cat > "$AGENT_ENV_DIR/.agent_context" << EOF
export AGENT_ID=test_1
export AGENT_TYPE=worker
export AGENT_DIR=$TEST_DIR
export AGENT_ENV_DIR=$TEST_DIR/__agent_environment
export ADMIN_MODE=false
export WORKER_MODE=true
export MEMORY_MODE=false
export MONITOR_MODE=false
EOF

    # Source agent_tools
    source "$PROJECT_DIR/src/agent_tools.sh"
}

# Teardown test environment
teardown() {
    cd "$PROJECT_DIR"
    rm -rf "$TEST_DIR"
}

# Test runner
run_test() {
    local test_name="$1"
    local test_function="$2"

    TESTS_RUN=$((TESTS_RUN + 1))
    echo "Running: $test_name"

    if "$test_function"; then
        echo -e "${GREEN}✓${NC} $test_name"
        TESTS_PASSED=$((TESTS_PASSED + 1))
    else
        echo -e "${RED}✗${NC} $test_name"
        TESTS_FAILED=$((TESTS_FAILED + 1))
    fi
}

# Assert functions
assert_equals() {
    [ "$1" = "$2" ]
}

assert_contains() {
    echo "$1" | grep -q "$2"
}

assert_file_exists() {
    [ -f "$1" ]
}

assert_dir_exists() {
    [ -d "$1" ]
}

# Tests
test_get_directory() {
    local output
    output=$(get_directory 3)

    assert_contains "$output" "src/test.c"
    assert_contains "$output" "test_dir/test.txt"
}

test_download_file() {
    download_file "src/test.c"

    assert_file_exists "$AGENT_ENV_DIR/test.c"
    assert_file_exists "$AGENT_ENV_DIR/.file_map"

    local content
    content=$(cat "$AGENT_ENV_DIR/test.c")
    assert_equals "$content" "test content"
}

test_download_file_not_found() {
    local output
    output=$(download_file "nonexistent.c" 2>&1)

    assert_contains "$output" "Error"
}

test_upload_no_changes() {
    local output
    output=$(upload "test message" 2>&1 || true)

    # Upload creates a commit (adds .file_map), so output should mention commit or push
    assert_contains "$output" "commit\|push\|Changes"
}

test_get_agent_info() {
    local output
    output=$(get_agent_info)

    assert_contains "$output" "test_1"
    assert_contains "$output" "worker"
}

test_agent_context_file() {
    assert_file_exists "$AGENT_ENV_DIR/.agent_context"

    source "$AGENT_ENV_DIR/.agent_context"

    assert_equals "$AGENT_ID" "test_1"
    assert_equals "$AGENT_TYPE" "worker"
}

test_list_agents() {
    # This test requires tmux, skip if not available
    if command -v tmux &> /dev/null; then
        local output
        output=$(list_agents 2>&1 || true)

        # Should either list agents or say session doesn't exist
        assert_contains "$output" "agent"
    fi
}

test_check_status() {
    local output
    output=$(check_status 2>&1 || true)

    assert_contains "$output" "Agent Swarm Status"
}

test_query_context() {
    local output
    output=$(query_context "test query" 2>&1)

    assert_contains "$output" "test query"
}

# MCP Profile tests
test_mcp_profiles_exist() {
    for profile in admin worker memory monitor; do
        assert_file_exists "$PROJECT_DIR/src/mcp_profiles/$profile.conf"
    done
}

test_mcp_admin_profile() {
    source "$PROJECT_DIR/src/mcp_profiles/admin.conf"

    assert_equals "$ADMIN_MODE" "true"
    assert_equals "$CAN_SPAWN_AGENTS" "true"
    assert_contains "$ADMIN_DESC" "ADMIN"
}

test_mcp_worker_profile() {
    source "$PROJECT_DIR/src/mcp_profiles/worker.conf"

    assert_equals "$WORKER_MODE" "true"
    assert_equals "$CAN_SPAWN_AGENTS" "false"
    assert_contains "$WORKER_DESC" "WORKER"
}

test_mcp_memory_profile() {
    source "$PROJECT_DIR/src/mcp_profiles/memory.conf"

    assert_equals "$MEMORY_MODE" "true"
    assert_contains "$MEMORY_DESC" "MEMORY"
}

test_mcp_monitor_profile() {
    source "$PROJECT_DIR/src/mcp_profiles/monitor.conf"

    assert_equals "$MONITOR_MODE" "true"
    assert_contains "$MONITOR_DESC" "MONITOR"
}

# Main test execution
main() {
    echo "==================================="
    echo "Perpendicular Agent Tools Tests"
    echo "==================================="
    echo ""

    setup

    # Run all tests
    run_test "test_get_directory" test_get_directory
    run_test "test_download_file" test_download_file
    run_test "test_download_file_not_found" test_download_file_not_found
    run_test "test_upload_no_changes" test_upload_no_changes
    run_test "test_get_agent_info" test_get_agent_info
    run_test "test_agent_context_file" test_agent_context_file
    run_test "test_list_agents" test_list_agents
    run_test "test_check_status" test_check_status
    run_test "test_query_context" test_query_context
    run_test "test_mcp_profiles_exist" test_mcp_profiles_exist
    run_test "test_mcp_admin_profile" test_mcp_admin_profile
    run_test "test_mcp_worker_profile" test_mcp_worker_profile
    run_test "test_mcp_memory_profile" test_mcp_memory_profile
    run_test "test_mcp_monitor_profile" test_mcp_monitor_profile

    teardown

    echo ""
    echo "==================================="
    echo "Test Results:"
    echo "  Total:   $TESTS_RUN"
    echo -e "  ${GREEN}Passed:${NC}  $TESTS_PASSED"
    echo -e "  ${RED}Failed:${NC}  $TESTS_FAILED"
    echo "==================================="

    if [ $TESTS_FAILED -gt 0 ]; then
        exit 1
    fi

    exit 0
}

main "$@"
