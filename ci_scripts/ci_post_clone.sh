#!/bin/sh
set -euo pipefail

# Xcode Cloud post-clone hook: install XcodeGen if absent and generate project
if ! command -v xcodegen >/dev/null 2>&1; then
  brew install xcodegen
fi

xcodegen generate --spec "$CI_PRIMARY_REPOSITORY_PATH/project.yml"
