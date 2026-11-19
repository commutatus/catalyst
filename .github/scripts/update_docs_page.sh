#!/usr/bin/env bash
set -euo pipefail

VERSION="$1"
DOCS_MARKDOWN="$2"

MONTH_DIR="docs-site/docs/release-notes"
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
  # Insert below the frontmatter + title header. A literal prepend pushes the
  # --- frontmatter --- block further down on every release until it ends up
  # mid-file, which breaks Docusaurus metadata for the page.
  # Anchor to the title this script writes — generated release bodies also
  # contain `# Catalyst vX.Y.Z` H1 lines which must not match here.
  if grep -q '^# Release Notes' "$MONTH_FILE"; then
    TITLE_LINE=$(grep -n '^# Release Notes' "$MONTH_FILE" | head -1 | cut -d: -f1)
    {
      head -n "$TITLE_LINE" "$MONTH_FILE"
      echo
      cat "$TMP_SECTION"
      tail -n "+$((TITLE_LINE + 1))" "$MONTH_FILE"
    } > "$TMP_COMBINED"
  else
    cat "$TMP_SECTION" "$MONTH_FILE" > "$TMP_COMBINED"
  fi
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
# Links point at the .md file so Docusaurus resolves them regardless of the page URL.
INDEX_FILE="$MONTH_DIR/index.md"
MONTH_LINK=$(basename "$MONTH_FILE" .md)
if [ -f "$INDEX_FILE" ]; then
  # Migrate legacy links (./<month> or ./Changelog/<month>) for this month to avoid duplicates
  perl -i -pe "s#\(\./(Changelog/)?$MONTH_LINK\)#(./$MONTH_LINK.md)#g" "$INDEX_FILE"
  if ! grep -qF "](./$MONTH_LINK.md)" "$INDEX_FILE"; then
    perl -i -pe "s|^## Recent Months$|## Recent Months\n\n- [$MONTH_LABEL](./$MONTH_LINK.md)|" "$INDEX_FILE"
  fi
fi

rm -f "$TMP_SECTION"
