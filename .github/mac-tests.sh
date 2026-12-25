#!/bin/bash
# Tests on the owner's Mac mini (pushed as mac-test/<name>). First word of .github/mac-part.txt:
#   unit    all unit tests                 screens  every screen on iPhone SE, Pro and Pro Max, plus the journeys
#   some    the unit test classes or tests named after it, e.g. "some OnlineGameTests PurchaseTests"
# Uses only simulators made here and deletes them at the end.
set -uo pipefail
cd "$(dirname "$0")/../app"
read -r PART REST < ../.github/mac-part.txt
OUT="$RESULTS_DIR"; mkdir -p "$OUT"
CREATED=(); FAILED=""
cleanup() { for id in "${CREATED[@]:-}"; do [ -n "$id" ] && { xcrun simctl shutdown "$id"; xcrun simctl delete "$id"; } >/dev/null 2>&1; done; }
trap cleanup EXIT
RT=$(xcrun simctl list runtimes -j | python3 -c "import json,sys; r=[x for x in json.load(sys.stdin)['runtimes'] if x.get('isAvailable') and x.get('platform')=='iOS']; r.sort(key=lambda x:[int(p) for p in x['version'].split('.')]); print(r[-1]['identifier'])")
newsim() { # label, device types to try; sets UDID
  local label=$1; shift; UDID=""
  for t in "$@"; do UDID=$(xcrun simctl create "FlareFrost-$label-$$" "com.apple.CoreSimulator.SimDeviceType.$t" "$RT" 2>/dev/null) && { echo "$label: $t, $RT" | tee -a "$OUT/devices.txt"; break; }; done
  [ -n "$UDID" ] || { echo "no simulator for $label"; exit 1; }
  CREATED+=("$UDID"); xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b >/dev/null
}
run() { # label, xcodebuild test arguments
  local label=$1; shift
  xcodebuild test-without-building -project FlareFrost.xcodeproj -scheme FlareFrost -configuration Debug -destination "id=$UDID" \
    -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" -parallel-testing-enabled NO \
    -test-timeouts-enabled YES -default-test-execution-time-allowance 600 -maximum-test-execution-time-allowance 1800 CODE_SIGNING_ALLOWED=NO "$@" > "$OUT/$label.txt" 2>&1
  local ok=$?
  grep -E "error:|Test Case .* (failed|passed)|Executed [0-9]+ tests|Golden |R3-1 edges|[*][*] " "$OUT/$label.txt" | sort -u | tee "$OUT/$label-summary.txt" | grep -E "error:|failed|Executed"
  [ $ok = 0 ] || FAILED="$FAILED $label"
}
git rev-parse HEAD > "$OUT/commit.txt"
xcodegen generate || exit 1
xcodebuild build-for-testing -project FlareFrost.xcodeproj -scheme FlareFrost -configuration Debug -destination "id=$SIMULATOR_ID" \
  -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" SWIFT_OPTIMIZATION_LEVEL=-O CODE_SIGNING_ALLOWED=NO > "$OUT/build.txt" 2>&1
grep -E "error:|[*][*] " "$OUT/build.txt" | sort -u | head -40
grep -qF "** TEST BUILD SUCCEEDED **" "$OUT/build.txt" || exit 1
case "$PART" in
unit) newsim pro iPhone-17-Pro iPhone-16-Pro; run unit -only-testing:FlareFrostTests ;;
some) newsim pro iPhone-17-Pro iPhone-16-Pro; A=(); for t in $REST; do A+=("-only-testing:FlareFrostTests/$t"); done; run some "${A[@]}" ;;
screens)
  U=FlareFrostUITests/ScreensUITests
  for d in "se iPhone-SE-3rd-generation" "pro iPhone-17-Pro iPhone-16-Pro" "max iPhone-17-Pro-Max iPhone-16-Pro-Max"; do
    newsim $d; L=${d%% *}
    export TEST_RUNNER_SCREENSHOT_DIR="$OUT/$L"; mkdir -p "$OUT/$L"
    run "screens-$L" -only-testing:$U -skip-testing:$U/test50_PlayLevelForRecording -skip-testing:$U/test51_AutoplayShowcase -skip-testing:$U/test30_AllLevels
    for f in "$OUT/$L"/*.png; do sips -Z 1100 -s format jpeg "$f" --out "${f%.png}.jpg" >/dev/null 2>&1 && rm "$f"; done
    xcrun simctl shutdown "$UDID"
  done ;;
esac
echo "failed: ${FAILED:-none}"
[ -z "$FAILED" ]
