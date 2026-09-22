#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != Darwin ]]; then
  echo 'iOS builds require a Mac with Xcode. This script does not launch cloud builds.' >&2
  exit 1
fi
command -v xcodegen >/dev/null || { echo 'Install XcodeGen on this Mac first.' >&2; exit 1; }
xcodebuild -version
(cd ios && xcodegen generate)
mkdir -p ios/build
# Use an existing available iPhone runtime; never download one implicitly.
sim_id="${CAMBUD_SIMULATOR_ID:-$(xcrun simctl list devices available -j | python3 -c 'import json,sys; d=json.load(sys.stdin); phones=[v for vs in d["devices"].values() for v in vs if v["name"].startswith("iPhone")]; print(next((v["udid"] for v in phones if v["state"]=="Booted"), phones[0]["udid"] if phones else ""))')}"
[[ -n "$sim_id" ]] || { echo 'Install an iPhone Simulator runtime in Xcode first.' >&2; exit 1; }
stamp="$(date +%Y%m%d-%H%M%S)"
xcodebuild test -project ios/CamBud.xcodeproj -scheme CamBud \
  -destination "platform=iOS Simulator,id=$sim_id" \
  -derivedDataPath ios/build/DerivedData \
  -resultBundlePath "ios/build/CamBud-$stamp.xcresult" \
  -parallel-testing-enabled NO -maximum-concurrent-test-simulator-destinations 1 \
  CODE_SIGNING_ALLOWED=NO | tee "ios/build/test-$stamp.log"
echo "Build and test evidence: ios/build/CamBud-$stamp.xcresult"
