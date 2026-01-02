#!/bin/bash
# Unit tests for perp

set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TEST_DIR="/tmp/perpendicular_perp_test_$$"

TESTS_RUN=0
TESTS_PASSED=0
TESTS_FAILED=0

RED='\033[0;31m'
GREEN='\033[0;32m'
NC='\033[0m'

setup() {
    mkdir -p "$TEST_DIR"
    cd "$TEST_DIR"
    git init -q
    git config user.email "test@test.com"
    git config user.name "Test User"

    # Create test files
    echo "test" > test.txt
    git add -A
    git commit -m "Initial" -q
}

teardown() {
    cd "$PROJECT_DIR"
    rm -rf "$TEST_DIR"
}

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

assert_equals() {
    [ "$1" = "$2" ]
}

assert_contains() {
    echo "$1" | grep -q "$2"
}

test_perp_script_exists() {
    assert_file_exists "$PROJECT_DIR/perp"
    assert_file_exists "$PROJECT_DIR/admin"
}

test_perp_validates_agent_type() {
    local output
    cd "$PROJECT_DIR"
    output=$(./perp invalid_type 2>&1 || true)

    assert_contains "$output" "Invalid agent type"
}

test_perp_accepts_valid_types() {
    for type in admin worker memory monitor; do
        local output
        cd "$PROJECT_DIR"
        output=$(echo "$type" | ./perp 2>&1 &)

        # Should not complain about invalid type
        assert_contains "$output" ""
    done
}

test_mcp_profiles_dir_exists() {
    assert_dir_exists "$PROJECT_DIR/src/mcp_profiles"
}

test_admin_launcher_exists() {
    assert_file_exists "$PROJECT_DIR/admin"

    # Check it's executable
    [ -x "$PROJECT_DIR/admin" ]
}

assert_file_exists() {
    [ -f "$1" ]
}

assert_dir_exists() {
    [ -d "$1" ]
}

main() {
    echo "==================================="
    echo "Perpendicular Perp Script Tests"
    echo "==================================="
    echo ""

    # Run tests that don't need git worktree
    run_test "test_perp_script_exists" test_perp_script_exists
    run_test "test_perp_validates_agent_type" test_perp_validates_agent_type
    run_test "test_mcp_profiles_dir_exists" test_mcp_profiles_dir_exists
    run_test "test_admin_launcher_exists" test_admin_launcher_exists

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
