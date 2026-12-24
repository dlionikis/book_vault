#!/bin/bash
set -eo pipefail

# iOS validation script - mirrors CI workflow (ios-tests.yml + api.yml Swift drift)
# Usage: ./scripts/ios-validate.sh [--lint-only|--build-only|--test-only|--skip-drift]
#
# Logs are written to: logs/ios-validate.log

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

# Setup logging
LOG_DIR="$PROJECT_ROOT/logs"
LOG_FILE="$LOG_DIR/ios-validate.log"
mkdir -p "$LOG_DIR"

# Log with timestamp to file and display to console
exec > >(tee -a "$LOG_FILE") 2>&1
echo ""
echo "========================================"
echo "iOS validation started: $(date)"
echo "========================================"

cd "$SCRIPT_DIR/../ios"

source "$SCRIPT_DIR/lib/validation-steps.sh"
install_step_trap

run_build() {
  CURRENT_STEP="iOS build"
  echo "🔨 Building iOS app..."
  # Use a specific simulator to avoid building for x86_64 (which has stricter Swift 6 warnings)
  local SIMULATOR_DEST
  SIMULATOR_DEST="$(_ios_simulator_dest)"
  echo "   Using simulator: $SIMULATOR_DEST"
  xcodebuild build \
    -scheme BookVault \
    -destination "$SIMULATOR_DEST" \
    CODE_SIGNING_ALLOWED=NO
}

run_tests() {
  CURRENT_STEP="iOS tests"
  echo "🧪 Running iOS tests..."
  # Tests need a specific simulator - find the first available iPhone simulator
  local SIMULATOR_DEST
  SIMULATOR_DEST="$(_ios_simulator_dest)"
  xcodebuild test \
    -scheme BookVault \
    -destination "$SIMULATOR_DEST" \
    -enableCodeCoverage YES \
    CODE_SIGNING_ALLOWED=NO
}

run_ui_tests() {
  CURRENT_STEP="iOS UI tests"
  echo "📱 Running iOS UI tests..."
  echo "   Note: flows beyond the login screen need a running backend"
  echo "         (npm run dev) with a seeded user (npm run e2e:seed)."
  local SIMULATOR_DEST
  SIMULATOR_DEST="$(_ios_simulator_dest)"
  # Separate scheme: keeps UI tests out of the default scheme, and therefore out of
  # validate:ios / validate:full. See docs/archive/completed-plans/ios-ui-testing-plan.md.
  #
  # Note: no CODE_SIGNING_ALLOWED=NO here, unlike the build and unit-test steps.
  # Skipping signing strips entitlements from the binary, so keychain writes fail
  # with -34018 (errSecMissingEntitlement) and login can never persist a session.
  # Unit tests never noticed because they do not exercise login.
  xcodebuild test \
    -scheme BookVault-UITests \
    -destination "$SIMULATOR_DEST"
}

case "${1:-all}" in
  --lint-only)  run_ios_lint ;;
  --build-only) run_build ;;
  --test-only)  run_tests ;;
  --ui-only)    run_ui_tests ;;
  --skip-drift) run_ios_lint && run_build && run_tests ;;
  all|"")       run_ios_drift_check && run_ios_lint && run_build && run_tests ;;
  *)            echo "Usage: $0 [--lint-only|--build-only|--test-only|--ui-only|--skip-drift]"; exit 1 ;;
esac

# Clear step tracking on success
CURRENT_STEP=""

echo -e "${GREEN}✅ iOS validation complete${NC}"
echo "   Log: $LOG_FILE"
