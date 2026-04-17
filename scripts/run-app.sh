#!/usr/bin/env bash
# Open the Xcode project so you can run the app (Option 1).
# After the project opens, select a simulator and press ⌘R in Xcode to run.

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT"

open TextInputModality.xcodeproj

echo "Project opened. In Xcode: choose a simulator (e.g. iPhone 16) and press ⌘R to run."
