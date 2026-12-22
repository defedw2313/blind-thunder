#!/bin/sh
set -euo pipefail

echo "Preparing Blind Thunder build #$CI_BUILD_NUMBER for Xcode Cloud..."
if [ -z "${APPLE_TEAM_ID:-}" ]; then
  echo "Warning: APPLE_TEAM_ID not set; Xcode Cloud automatic signing will be used."
fi
