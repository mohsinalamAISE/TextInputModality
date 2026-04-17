#!/usr/bin/env bash
# Build ODRManager and TextInputUI packages (DEV-2).
# Does not run the iOS app; use Xcode to run the app (see RUN.md).

set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT"

echo "Building Packages/ODRManager..."
swift build --package-path Packages/ODRManager

echo "Building Packages/TextInputUI..."
swift build --package-path Packages/TextInputUI

echo "Done. To run the app, open the project in Xcode and press ⌘R (see RUN.md)."
