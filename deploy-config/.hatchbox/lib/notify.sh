#!/bin/bash
# Shared Hatchbox notification helper
# Usage: notify.sh <event_type>
# event_type: "pre_build", "post_deploy", or "failed_deploy"
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

RAILS_LOG_LEVEL=fatal HATCHBOX_EVENT_TYPE="$1" bin/rails runner "$SCRIPT_DIR/hatchbox_notification.rb"
