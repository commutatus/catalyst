#!/bin/bash
# Usage: send_slack "title" "emoji" "message" "hatchbox_button_text" "hatchbox_button_url" ["hatchbox_button_style"] ["app_button_text" "app_button_url"]

send_slack() {
  local title="$1"
  local emoji="$2"
  local message="$3"
  local hatchbox_button_text="$4"
  local hatchbox_button_url="$5"
  local hatchbox_button_style="${6:-}"
  local app_button_text="${7:-}"
  local app_button_url="${8:-}"

  # Build buttons array
  local hatchbox_button_style_attr=""
  if [[ -n "$hatchbox_button_style" ]]; then
    hatchbox_button_style_attr=", \"style\": \"$hatchbox_button_style\""
  fi

  local buttons="[{\"type\": \"button\", \"text\": {\"type\": \"plain_text\", \"text\": \"$hatchbox_button_text\"}, \"url\": \"$hatchbox_button_url\"$hatchbox_button_style_attr}"

  if [[ -n "$app_button_text" && -n "$app_button_url" ]]; then
    buttons+=", {\"type\": \"button\", \"text\": {\"type\": \"plain_text\", \"text\": \"$app_button_text\"}, \"url\": \"$app_button_url\", \"style\": \"primary\"}"
  fi

  buttons+="]"

  # Build Slack payload with improved formatting
  local payload="{\"blocks\": [
    {\"type\": \"header\", \"text\": {\"type\": \"plain_text\", \"text\": \"$title\", \"emoji\": true}},
    {\"type\": \"section\", \"text\": {\"type\": \"mrkdwn\", \"text\": \":$emoji: $message\"}},
    {\"type\": \"divider\"},
    {\"type\": \"actions\", \"elements\": $buttons}
  ]}"

  # Send to Slack webhook
  local response
  response=$(curl -s -X POST -H 'Content-type: application/json' --data "$payload" "$SLACK_WEBHOOK" 2>&1)
  local curl_exit_code=$?

  if [[ $curl_exit_code -ne 0 ]]; then
    echo "Error: Slack notification failed (curl exit code: $curl_exit_code)" >&2
    echo "Response: $response" >&2
  elif [[ -n "$response" ]]; then
    echo "Slack response: $response" >&2
  fi
}