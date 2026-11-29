#!/usr/bin/env bash
# Build, install and launch Precisión on the connected iPhone.
#
# The app is signed with a free Personal Team profile, so the signature expires
# after 7 days: run this again to reinstall it.
set -euo pipefail

export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
DEVICE_ID="${DEVICE_ID:-00008140-000200893611801C}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP="$ROOT/build/Build/Products/Debug-iphoneos/Precision.app"

cd "$ROOT"

echo "==> Building for device $DEVICE_ID"
"$DEVELOPER_DIR/usr/bin/xcodebuild" \
  -project Precision.xcodeproj \
  -scheme Precision \
  -configuration Debug \
  -destination "id=$DEVICE_ID" \
  -derivedDataPath build \
  -allowProvisioningUpdates \
  -quiet \
  build

echo "==> Installing"
xcrun devicectl device install app --device "$DEVICE_ID" "$APP"

echo "==> Launching (unlock the iPhone first)"
xcrun devicectl device process launch --device "$DEVICE_ID" --terminate-existing com.hilario.precision || \
  echo "Installed, but the launch was refused. Unlock the iPhone and open Precisión by hand."
