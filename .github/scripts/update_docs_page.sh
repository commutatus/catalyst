#!/usr/bin/env bash
set -euo pipefail

VERSION="$1"
DOCS_MARKDOWN="$2"

MONTH_DIR="docs-site/docs/Changelog"
MONTH_FILE="$MONTH_DIR/$(date +%Y-%m).md"
MONTH_LABEL=$(date +"%B %Y")
SIDEBAR_POS=$(date +%Y%m)
DATE=$(date +%Y-%m-%d)

mkdir -p "$MONTH_DIR"

TMP_SECTION=$(mktemp)
{
  echo "## $VERSION ($DATE)"
  echo ""
  echo "$DOCS_MARKDOWN"
  echo ""
} > "$TMP_SECTION"

if [ -f "$MONTH_FILE" ]; then
  TMP_COMBINED=$(mktemp)
  cat "$TMP_SECTION" "$MONTH_FILE" > "$TMP_COMBINED"
  mv "$TMP_COMBINED" "$MONTH_FILE"
  rm -f "$TMP_COMBINED"
else
  {
    echo "---"
    echo "sidebar_position: $SIDEBAR_POS"
    echo "---"
    echo ""
    echo "# Release Notes — $MONTH_LABEL"
    echo ""
    cat "$TMP_SECTION"
  } > "$MONTH_FILE"
fi

rm -f "$TMP_SECTION"
