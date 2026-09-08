#!/usr/bin/env bash
# Package the repository source into a distributable archive.
#
# Usage:
#   ./build/package_source_archive.sh
#   ./build/package_source_archive.sh dist/source dsp_BWAppManager-source
#
# Output:
#   - .zip if `zip` is available
#   - .tar.gz fallback otherwise

set -euo pipefail

OUTPUT_DIR="${1:-dist/source}"
BASENAME="${2:-dsp_BWAppManager-source}"
STAMP="$(date +%Y%m%d_%H%M)"

mkdir -p "$OUTPUT_DIR"

if command -v zip >/dev/null 2>&1; then
  ARCHIVE_PATH="$OUTPUT_DIR/${BASENAME}-${STAMP}.zip"
  zip -r "$ARCHIVE_PATH" . -x ".git/*" "dist/*"
else
  ARCHIVE_PATH="$OUTPUT_DIR/${BASENAME}-${STAMP}.tar.gz"
  tar --exclude=".git" --exclude="dist" -czf "$ARCHIVE_PATH" .
fi

echo "Created source archive: $ARCHIVE_PATH"

