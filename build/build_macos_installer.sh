#!/usr/bin/env bash
# Build macOS distributable zip from a compiled MATLAB standalone output.
#
# Usage:
#   ./build/build_macos_installer.sh
#   ./build/build_macos_installer.sh dist/maci64 dist/installer BWAppManager
#
# Notes:
#   - This script does not compile MATLAB code.
#   - Run buildBWAppManagerStandalone first.
set -euo pipefail

BUILD_DIR="${1:-dist/maci64}"
OUTPUT_DIR="${2:-dist/installer}"
APP_NAME="${3:-BWAppManager}"

if [[ ! -d "$BUILD_DIR" ]]; then
  echo "Build directory not found: $BUILD_DIR" >&2
  exit 1
fi

mkdir -p "$OUTPUT_DIR"
STAMP="$(date +%Y%m%d_%H%M)"
ZIP_PATH="$OUTPUT_DIR/${APP_NAME}-macos-${STAMP}.zip"

if command -v ditto >/dev/null 2>&1; then
  ditto -c -k --sequesterRsrc --keepParent "$BUILD_DIR" "$ZIP_PATH"
else
  (cd "$(dirname "$BUILD_DIR")" && zip -r "$ZIP_PATH" "$(basename "$BUILD_DIR")")
fi

echo "Packaged macOS archive: $ZIP_PATH"
echo "Optional: convert to .pkg with pkgbuild/productbuild for installer UX."
