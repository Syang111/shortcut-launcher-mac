#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="${ROOT_DIR}/dist"
ZIP_PATH="${DIST_DIR}/ShortcutLauncher-macOS.zip"
DMG_PATH="${DIST_DIR}/ShortcutLauncher-macOS.dmg"
VOLUME_NAME="ShortcutLauncher"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/shortcut-launcher-dmg.XXXXXX")"

cleanup() {
  rm -rf "${TMP_DIR}"
}
trap cleanup EXIT

"${ROOT_DIR}/scripts/package-app.sh"

mkdir -p "${TMP_DIR}/payload"
ditto -x -k "${ZIP_PATH}" "${TMP_DIR}/payload"
ln -s /Applications "${TMP_DIR}/payload/Applications"

rm -f "${DMG_PATH}"
hdiutil create \
  -volname "${VOLUME_NAME}" \
  -srcfolder "${TMP_DIR}/payload" \
  -ov \
  -format UDZO \
  "${DMG_PATH}"

echo "Note: ${DMG_PATH} is unsigned and not notarized."
echo "Users will need to right-click the app and choose Open on first launch."
echo "Packaged:"
echo "  ${DMG_PATH}"
