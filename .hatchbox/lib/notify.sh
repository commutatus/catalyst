#!/bin/bash
# Shared Hatchbox notification helper
# Usage: notify.sh <event_type>
# event_type: "pre_build", "post_deploy", or "failed_deploy"
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

VALUES_FILE=$(mktemp)
RAILS_LOG_LEVEL=fatal bin/rails runner "Rails.logger = Logger.new(File::NULL); File.write('$VALUES_FILE', \"#{Rails.configuration.x.project_settings.name}\n#{Rails.application.credentials.dig(:be_url)}\")" >/dev/null 2>&1 || true
PROJECT_NAME=$(sed -n '1p' "$VALUES_FILE")
APP_URL=$(sed -n '2p' "$VALUES_FILE")
rm -f "$VALUES_FILE"
export PROJECT_NAME APP_URL

ruby "$SCRIPT_DIR/hatchbox_notification.rb" "$1"
