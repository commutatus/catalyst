#!/usr/bin/env bash
# Checks onboardings the way a reviewer would: the format, each step's target on its page, and a walk
# through every tour in Chrome with a screenshot per step (feature-app/artifacts/onboarding_tours/<key>/).
# Usage: .github/scripts/check_onboarding.sh [key,key]   (no keys: every onboarding)
set -euo pipefail
cd "$(dirname "$0")/../../feature-app"

export RAILS_ENV=test ONBOARDING="${1:-}" ONBOARDING_SCREENSHOTS=1
rm -rf artifacts/onboarding_tours

bundle exec rspec spec/catalyst/onboarding_spec.rb spec/catalyst/onboarding_tours_system_spec.rb
