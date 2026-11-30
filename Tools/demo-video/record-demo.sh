#!/bin/bash
# Records the paced demo walkthrough (ParkioUITests/DemoWalkthroughUITests) on a
# simulator: one full take, with per-scene timestamps for cutting clips.
#
#   Tools/demo-video/record-demo.sh <simulator-udid> <output-dir> [suffix]
#
# Fresh install each run (no saved tracker state or My Day items), location set
# inside EPCOT beside Spaceship Earth, clean status bar. Location and status bar
# are reset afterwards, so LocationServiceBalanceTests still passes.
set -euo pipefail

UDID="$1"; OUT="$2"; SUFFIX="${3:-}"
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
BUNDLE_ID="HHCQ35BDZY"
DD="/tmp/parkio-demo-dd"
MARKS="/tmp/parkio-demo-marks.txt"
SPACESHIP_EARTH="28.3747,-81.5494"
mkdir -p "$OUT"

xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
xcrun simctl status_bar "$UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl location "$UDID" set "$SPACESHIP_EARTH"

cleanup() {
  xcrun simctl status_bar "$UDID" clear || true
  xcrun simctl location "$UDID" set "$SPACESHIP_EARTH" || true   # the point LocationServiceBalanceTests expects
}
trap cleanup EXIT

xcodebuild build-for-testing -project "$ROOT/Parkio.xcodeproj" -scheme Parkio \
  -destination "id=$UDID" -derivedDataPath "$DD" -only-testing:ParkioUITests/DemoWalkthroughUITests -quiet
APP="$(find "$DD/Build/Products" -maxdepth 2 -name 'Parkio.app' | head -1)"

# Fresh install: no saved state, location permission pre-granted (no prompt on camera).
xcrun simctl uninstall "$UDID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl install "$UDID" "$APP"
xcrun simctl privacy "$UDID" grant location "$BUNDLE_ID"

rm -f "$MARKS"
FULL="$OUT/full-walkthrough$SUFFIX.mp4"
xcrun simctl io "$UDID" recordVideo --codec=h264 --force "$FULL" &
REC=$!
sleep 2
START="$(python3 -c 'import time; print(time.time())')"
echo "$START" > "$OUT/.record-start$SUFFIX"

set +e
TEST_RUNNER_PARKIO_DEMO=1 TEST_RUNNER_PARKIO_DEMO_MARKS="$MARKS" \
xcodebuild test-without-building -project "$ROOT/Parkio.xcodeproj" -scheme Parkio \
  -destination "id=$UDID" -derivedDataPath "$DD" \
  -only-testing:ParkioUITests/DemoWalkthroughUITests/testFullWalkthrough
STATUS=$?
set -e

sleep 1
kill -INT "$REC"; wait "$REC" 2>/dev/null || true
cp "$MARKS" "$OUT/marks$SUFFIX.txt" 2>/dev/null || true
echo "test status: $STATUS"
exit $STATUS
