#!/bin/bash

# Slack Release Notification Script
# Usage: ./notify_slack_release.sh <version> <repository> <slack_webhook_url>

set -e

if [ $# -lt 3 ]; then
  echo "Usage: $0 <version> <repository> <slack_webhook_url>"
  echo "Example: $0 v2.0.3 commutatus/lamby https://hooks.slack.com/services/..."
  exit 1
fi

VERSION=$1
REPOSITORY=$2
SLACK_WEBHOOK_URL=$3
CURRENT_DATE=$(date +%Y-%m-%d)

# Handle the notification message - properly escape for JSON
if [ $# -ge 4 ]; then
  # Use printf to properly escape the message for JSON
  NOTIFICATION_MESSAGE=$(echo "$4" | sed 's/\\/\\\\/g' | sed 's/"/\\"/g' | sed ':a;N;$!ba;s/\n/\\n/g')
else
  # Default message if none provided
  NOTIFICATION_MESSAGE="A new version of $REPO_NAME has been released. Check the release notes for more details."  
fi

# Extract repo name for display
REPO_NAME=$(echo "$REPOSITORY" | cut -d'/' -f2)

# Construct URLs
REPO_URL="https://github.com/$REPOSITORY"
RELEASE_URL="https://github.com/$REPOSITORY/releases/tag/$VERSION"

echo "Sending Slack notification for release $VERSION..."

curl -X POST -H 'Content-type: application/json' --data "{
	\"blocks\": [
		{
			\"type\": \"header\",
			\"text\": {
				\"type\": \"plain_text\",
				\"text\": \"🚀 New Release: $VERSION\",
				\"emoji\": true
			}
		},
		{
			\"type\": \"section\",
			\"text\": {
				\"type\": \"mrkdwn\",
				\"text\": \"$NOTIFICATION_MESSAGE\"
			}
		},
		{
			\"type\": \"divider\"
		},
		{
			\"type\": \"actions\",
			\"elements\": [
				{
					\"type\": \"button\",
					\"text\": {
						\"type\": \"plain_text\",
						\"text\": \"📂 View Repository\",
						\"emoji\": true
					},
					\"url\": \"$REPO_URL\"
				},
				{
					\"type\": \"button\",
					\"text\": {
						\"type\": \"plain_text\",
						\"text\": \"🔖 View Release\",
						\"emoji\": true
					},
					\"style\": \"primary\",
					\"url\": \"$RELEASE_URL\"
				}
			]
		},
		{
			\"type\": \"context\",
			\"elements\": [
				{
					\"type\": \"mrkdwn\",
					\"text\": \"Released on *$CURRENT_DATE* | Maintained by *Commutatus Team*\"
				}
			]
		}
	]
}" "$SLACK_WEBHOOK_URL"

if [ $? -eq 0 ]; then
  echo "✅ Slack notification sent successfully!"
else
  echo "❌ Failed to send Slack notification"
  exit 1
fi
