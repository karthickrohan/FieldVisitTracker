#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
device="${1:-iPhone 17 Pro}"
id=$(xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, sys
devices = [d for runtime, group in json.load(sys.stdin)["devices"].items()
           if ".iOS-" in runtime for d in group if d["name"] == sys.argv[1]]
if not devices:
    sys.exit("Install the requested simulator or pass an available iPhone name to ./run.sh")
print(next((d for d in devices if d["state"] == "Booted"), devices[-1])["udid"])' "$device")
out="$HOME/Library/Developer/Xcode/DerivedData/FieldVisitTracker-Run"
xcodebuild -quiet -scheme FieldVisitTracker -destination "id=$id" -derivedDataPath "$out" build
xcrun simctl bootstatus "$id" -b
open -a Simulator --args -CurrentDeviceUDID "$id"
xcrun simctl install "$id" "$out"/Build/Products/Debug-iphonesimulator/FieldVisitTracker.app
xcrun simctl launch --terminate-running-process "$id" com.karthick.FieldVisitTracker
