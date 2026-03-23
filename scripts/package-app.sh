#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED_DATA_PATH="${ROOT_DIR}/.deriveddata/release-package"
DIST_DIR="${ROOT_DIR}/dist"
APP_NAME="ShortcutLauncher.app"
APP_PATH="${DERIVED_DATA_PATH}/Build/Products/Release/${APP_NAME}"
ZIP_PATH="${DIST_DIR}/ShortcutLauncher-macOS.zip"

mkdir -p "${DIST_DIR}"
rm -rf "${DERIVED_DATA_PATH}"

echo "Building ${APP_NAME} (Release)..."
xcodebuild \
  -project "${ROOT_DIR}/ShortcutLauncher.xcodeproj" \
  -scheme ShortcutLauncher \
  -configuration Release \
  -destination "platform=macOS" \
  -derivedDataPath "${DERIVED_DATA_PATH}" \
  CODE_SIGNING_ALLOWED=NO \
  build

if [[ ! -d "${APP_PATH}" ]]; then
  echo "Build finished but app not found: ${APP_PATH}" >&2
  exit 1
fi

rm -f "${ZIP_PATH}"
ditto -c -k --sequesterRsrc --keepParent "${APP_PATH}" "${ZIP_PATH}"

echo "Packaged:"
echo "  ${ZIP_PATH}"
