#!/bin/bash
set -euo pipefail

# Check if we have the current tag as an argument
if [ $# -lt 1 ]; then
  echo "Usage: $0 <current-tag>"
  exit 1
fi

CURRENT_TAG=$1
echo "Generating changelog for tag: $CURRENT_TAG"

# Find the previous tag
PREVIOUS_TAG=$(git describe --tags --abbrev=0 $CURRENT_TAG^ 2>/dev/null || echo "")

if [ -z "$PREVIOUS_TAG" ]; then
  echo "No previous tag found, generating changelog from all history"
  # Get the first commit if no previous tag exists
  PREVIOUS_COMMIT=$(git rev-list --max-parents=0 HEAD)
  PR_RANGE="$PREVIOUS_COMMIT..$CURRENT_TAG"
else
  echo "Previous tag: $PREVIOUS_TAG"
  PR_RANGE="$PREVIOUS_TAG..$CURRENT_TAG"
fi

# Extract version number without 'v' prefix
VERSION=${CURRENT_TAG#v}
echo "Version: $VERSION"

# Get all PR numbers merged between the tags
echo "Finding merged PRs between $PR_RANGE..."
MERGED_PRS=$(git log $PR_RANGE --oneline | grep -o '#[0-9]\+' | sed 's/#//')

# Generate the changelog
CHANGELOG="# Changelog for version $VERSION\n\n"

if [ -z "$MERGED_PRS" ]; then
  echo "No merged PRs found between $PR_RANGE"
  CHANGELOG+="No PRs merged in this release.\n"
else
  echo "Found merged PRs: $MERGED_PRS"
  
  # For each PR, extract the changelog section
  for PR_NUMBER in $MERGED_PRS; do
    PR_DATA=$(gh pr view $PR_NUMBER --json title,body)
    
    PR_TITLE=$(echo "$PR_DATA" | jq -r '.title')
    PR_BODY=$(echo "$PR_DATA" | jq -r '.body')
    
    # Extract content between "## Changelog" and next section (or end of file)
    CHANGELOG_SECTION=$(echo "$PR_BODY" | awk '/## Changelog/{flag=1;next}/## /{flag=0}flag')
    
    # Only include PRs that have a changelog section
    if [ ! -z "$CHANGELOG_SECTION" ]; then
      CHANGELOG+="## PR #$PR_NUMBER: $PR_TITLE\n\n"
      CHANGELOG+="$CHANGELOG_SECTION\n\n"
    fi
  done
fi

# Output the changelog
echo -e "$CHANGELOG"

# Save to file
echo -e "$CHANGELOG" > CHANGELOG.md
echo "Changelog written to CHANGELOG.md"
