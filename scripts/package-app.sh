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

# Re-sign the full app bundle so the packaged app has a coherent signature.
# Without this, CODE_SIGNING_ALLOWED=NO can leave a linker-signed executable
# inside an unsigned bundle, which Gatekeeper reports as a damaged app.
codesign \
  --force \
  --deep \
  --sign - \
  --timestamp=none \
  "${APP_PATH}"

codesign --verify --deep --strict --verbose=2 "${APP_PATH}"

rm -f "${ZIP_PATH}"
ditto -c -k --sequesterRsrc --keepParent "${APP_PATH}" "${ZIP_PATH}"

echo "Note: ${APP_NAME} is ad-hoc signed for packaging and local testing."
echo "For GitHub distribution without a Developer ID certificate, users must"
echo "right-click the app and choose Open on first launch."
echo "Packaged:"
echo "  ${ZIP_PATH}"
