#!/usr/bin/env bash
# Builds Demo.xcodeproj, runs both screens on a fresh iOS Simulator device,
# checks the app is still running after each launch, saves screenshots to
# Demo/Screenshots, and deletes the device. Used locally and in CI.
set -euo pipefail

cd "$(dirname "$0")/.."
BUNDLE_ID="com.rajatlakhina.LocalizationGateDemo"
OUT="Demo/Screenshots"
DEVICE_NAME="LocalizationGate-$(date +%s)"

RUNTIME=$(xcrun simctl list runtimes available -j \
  | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="iOS"]; print(r[-1]["identifier"])')
DEVICE_TYPE=$(xcrun simctl list devicetypes -j | python3 -c '
import json, re, sys
best = None
for d in json.load(sys.stdin)["devicetypes"]:
    m = re.fullmatch(r"iPhone (\d+) Pro", d["name"])
    if m and (best is None or int(m.group(1)) > best[0]):
        best = (int(m.group(1)), d["identifier"])
print(best[1] if best else "com.apple.CoreSimulator.SimDeviceType.iPhone-16-Pro")')
UDID=$(xcrun simctl create "$DEVICE_NAME" "$DEVICE_TYPE" "$RUNTIME")
echo "Created $DEVICE_NAME ($UDID) type=$DEVICE_TYPE runtime=$RUNTIME"
trap 'xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true; xcrun simctl delete "$UDID" >/dev/null 2>&1 || true; echo "Deleted $UDID"' EXIT

rm -rf build
xcodebuild -project Demo.xcodeproj -scheme Demo -configuration Debug \
  -destination "id=$UDID" -derivedDataPath build CODE_SIGNING_ALLOWED=NO build > build-xcodebuild.log 2>&1 || { grep -E "error:" build-xcodebuild.log; exit 1; }
grep "\*\* BUILD" build-xcodebuild.log
APP="build/Build/Products/Debug-iphonesimulator/Demo.app"

xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 || true
xcrun simctl install "$UDID" "$APP"
mkdir -p "$OUT"

shoot() {
  local screen="$1" file="$2"
  xcrun simctl terminate "$UDID" "$BUNDLE_ID" >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" "$BUNDLE_ID" -screen "$screen"
  sleep 6
  local services
  services=$(xcrun simctl spawn "$UDID" launchctl list)
  if ! grep -q "$BUNDLE_ID" <<<"$services"; then
    echo "App is not running after launching screen '$screen'" >&2
    exit 1
  fi
  echo "Running after launch: screen=$screen"
  xcrun simctl io "$UDID" screenshot "$OUT/$file"
}

shoot gate gate.png
shoot prompt prompt.png
echo "Screenshots: $OUT/gate.png $OUT/prompt.png"
