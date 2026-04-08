#!/bin/bash

PR_TITLE="$1"
PR_BODY="$2"
API_KEY="$3"
MODEL_NAME="$4"

if [ -z "$PR_TITLE" ] || [ -z "$PR_BODY" ] || [ -z "$API_KEY" ] || [ -z "$MODEL_NAME" ]; then
  echo "Usage: $0 <PR_TITLE> <PR_BODY> <API_KEY> <MODEL_NAME>"
  exit 1
fi

# Safely escape PR body
BODY=$(jq -Rs . <<< "$PR_BODY")
TITLE=$(jq -Rs . <<< "$PR_TITLE")

RESPONSE=$(curl -s https://openrouter.ai/api/v1/chat/completions \
  -H "Authorization: Bearer $API_KEY" \
  -H "Content-Type: application/json" \
  -d "{
    \"model\": \"$MODEL_NAME\",
    \"temperature\": 0,
    \"messages\": [
      {
        \"role\": \"system\",
        \"content\": \"You are a strict data extraction engine. Only use information explicitly present in the input. Do not infer, assume, summarize beyond given data, or hallucinate. If information is missing, return null.\"
      },
      {
        \"role\": \"user\",
        \"content\": \"Extract structured data from this PR.

STRICT RULES:
- ONLY use information present in the PR title or body
- DO NOT add assumptions or inferred meaning
- DO NOT rewrite meaning
- DO NOT hallucinate missing fields
- If something is not present, return null
- Output MUST be valid JSON only (no text outside JSON)

FORMAT:
{
  \\\"slack_message\\\": string,
  \\\"markdown_content\\\": string,
  \\\"summary\\\": string,
  \\\"type\\\": string,
  \\\"scope\\\": string,
  \\\"breaking_changes\\\": string | null,
  \\\"features\\\": string[] ,
  \\\"fixes\\\": string[] ,
  \\\"raw_excerpt\\\": string
}

INPUT:
PR Title:
$PR_TITLE

PR Body:
$PR_BODY
\"
      }
    ]
  }")

CONTENT=$(echo "$RESPONSE" | jq -r '.choices[0].message.content // empty')

# Validate strict JSON
if echo "$CONTENT" | jq . >/dev/null 2>&1; then
  echo "$CONTENT" | jq .
else
  echo '{
    "slack_message": "PR merged",
    "markdown_content": "Fallback",
    "summary": null,
    "type": null,
    "scope": null,
    "breaking_changes": null,
    "features": [],
    "fixes": [],
    "raw_excerpt": null
  }'
fi