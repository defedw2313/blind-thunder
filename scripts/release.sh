#!/usr/bin/env bash
set -euo pipefail

# Blind Thunder iOS Archive, Validate & Upload Script (run on macOS with Xcode 16+)
# Required env vars (NEVER commit secrets into Git):
#   APPLE_TEAM_ID
#   PROVISIONING_PROFILE_NAME
#   ASC_KEY_ID
#   ASC_ISSUER_ID
#   ASC_KEY_PATH   (absolute path to AuthKey_<KEY_ID>.p8 outside the repo)

: "${APPLE_TEAM_ID:?Set APPLE_TEAM_ID}"
: "${PROVISIONING_PROFILE_NAME:?Set PROVISIONING_PROFILE_NAME}"
: "${ASC_KEY_ID:?Set ASC_KEY_ID}"
: "${ASC_ISSUER_ID:?Set ASC_ISSUER_ID}"
: "${ASC_KEY_PATH:?Set ASC_KEY_PATH}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
BUILD_DIR="${PROJECT_DIR}/build"
ARCHIVE_PATH="${BUILD_DIR}/BlindThunder.xcarchive"
EXPORT_DIR="${BUILD_DIR}/export"

mkdir -p "${BUILD_DIR}" "${EXPORT_DIR}"

echo "1) Generating Xcode project via XcodeGen..."
xcodegen generate --spec "${PROJECT_DIR}/project.yml"

echo "2) Archiving Release build..."
xcodebuild archive \
  -project "${PROJECT_DIR}/BlindThunder.xcodeproj" \
  -scheme BlindThunder \
  -configuration Release \
  -destination "generic/platform=iOS" \
  -archivePath "${ARCHIVE_PATH}" \
  DEVELOPMENT_TEAM="${APPLE_TEAM_ID}" \
  PROVISIONING_PROFILE_SPECIFIER="${PROVISIONING_PROFILE_NAME}" \
  CODE_SIGN_STYLE=Manual

echo "3) Exporting IPA..."
envsubst < "${PROJECT_DIR}/ExportOptions.plist" > "${BUILD_DIR}/ExportOptions.resolved.plist"
xcodebuild -exportArchive \
  -archivePath "${ARCHIVE_PATH}" \
  -exportOptionsPlist "${BUILD_DIR}/ExportOptions.resolved.plist" \
  -exportPath "${EXPORT_DIR}"

IPA_PATH="$(find "${EXPORT_DIR}" -name '*.ipa' | head -n 1)"
if [[ -z "${IPA_PATH}" ]]; then
  echo "ERROR: IPA not found in ${EXPORT_DIR}" >&2
  exit 1
fi

echo "4) Validating IPA with App Store Connect (altool)..."
# Note: iOS App Store uses `altool` (or Transporter / Fastlane).
# `notarytool` is strictly for macOS notarization outside the Mac App Store.
xcrun altool --validate-app \
  -f "${IPA_PATH}" \
  -t ios \
  --apiKey "${ASC_KEY_ID}" \
  --apiIssuer "${ASC_ISSUER_ID}" \
  --p8-file-path "${ASC_KEY_PATH}"

echo "5) Uploading IPA to App Store Connect / TestFlight..."
xcrun altool --upload-app \
  -f "${IPA_PATH}" \
  -t ios \
  --apiKey "${ASC_KEY_ID}" \
  --apiIssuer "${ASC_ISSUER_ID}" \
  --p8-file-path "${ASC_KEY_PATH}"

echo "Done! Check TestFlight processing status in App Store Connect (typically 5-15 min)."
