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

# Idempotency guard: skip if this version is already documented (e.g. on job re-runs)
VERSION_ESC=$(printf '%s' "$VERSION" | sed 's/[][\\.^*$+?()|{}]/\\&/g')
if [ -f "$MONTH_FILE" ] && grep -q "^## ${VERSION_ESC} (" "$MONTH_FILE"; then
  echo "Version $VERSION already documented in $MONTH_FILE; skipping."
  exit 0
fi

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

# Keep the "Recent Months" links in index.md in sync so it never points at a missing file.
# Note: index.md is served at /docs/Changelog (no trailing slash), so relative links must
# include the Changelog/ segment to resolve to /docs/Changelog/<month>.
INDEX_FILE="$MONTH_DIR/index.md"
MONTH_LINK=$(basename "$MONTH_FILE" .md)
if [ -f "$INDEX_FILE" ]; then
  # Migrate any legacy link (./<month>) for this month to avoid duplicates
  perl -i -pe "s|\(\./$MONTH_LINK\)|(./Changelog/$MONTH_LINK)|g" "$INDEX_FILE"
  if ! grep -qF "](./Changelog/$MONTH_LINK)" "$INDEX_FILE"; then
    perl -i -pe "s|^## Recent Months$|## Recent Months\n\n- [$MONTH_LABEL](./Changelog/$MONTH_LINK)|" "$INDEX_FILE"
  fi
fi

rm -f "$TMP_SECTION"
