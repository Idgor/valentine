#!/bin/zsh
set -eu
cd "${0:A:h}"
if [[ -f Parla/AppConfig.swift ]]; then
  [[ -s .env.backend ]] || { echo "Missing .env.backend"; exit 1; }
  app="$PWD/DerivedData/Stage/Build/Products/Debug-iphonesimulator/Parla.app"
  xcodebuild -project Parla.xcodeproj -scheme Parla -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$PWD/DerivedData/Stage" build
  [[ ${1:-} != --check ]] || exit 0
else
source ./.env.stage
print -r -- "Authorization: Bearer $PARLA_APP_TOKEN" | curl -q -fsS --max-time 20 -H @- -o /dev/null -w 'GET /v1/state HTTP %{http_code}\n' "$PARLA_API_BASE/v1/state"
if [[ ${1:-} == --check ]]; then exit 0; fi
app="$PWD/DerivedData/Stage/Build/Products/Debug-iphonesimulator/Parla.app"
if [[ ${1:-} != --launch || ! -d "$app" ]]; then
  xcodebuild -project Parla.xcodeproj -scheme Parla -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath "$PWD/DerivedData/Stage" PARLA_EMBED_LOCAL_KEY=NO build
fi
fi
devices=$(xcrun simctl list devices available)
device=$(print -r -- "$devices" | awk -F '[()]' '/iPhone.*Booted/ {print $(NF-3); exit}')
if [[ -z "$device" ]]; then
  device=$(print -r -- "$devices" | awk -F '[()]' '/iPhone.*Shutdown/ {print $(NF-3); exit}')
  [[ -n "$device" ]] || { echo "Установите симулятор iPhone в Xcode"; exit 1; }
  xcrun simctl boot "$device"
fi
xcrun simctl bootstatus "$device" -b
bundleID=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
xcrun simctl install "$device" "$app"
if [[ -f Parla/AppConfig.swift ]]; then
  SIMCTL_CHILD_PARLA_STAGE_JWT_SECRET="$(<.env.backend)" xcrun simctl launch --terminate-running-process "$device" "$bundleID"
else
  SIMCTL_CHILD_PARLA_API_BASE="$PARLA_API_BASE" SIMCTL_CHILD_PARLA_ACCOUNT_ID="$PARLA_ACCOUNT_ID" SIMCTL_CHILD_PARLA_APP_TOKEN="$PARLA_APP_TOKEN" xcrun simctl launch --terminate-running-process "$device" "$bundleID" --backend
fi
developer=$(xcode-select -p)
hub="$developer/../Applications/DeviceHub.app"
if [[ -d "$hub" ]]; then
  open -a "$hub" "devices://manage/select?id=$device" || open "$hub"
else
  open "$developer/Applications/Simulator.app" --args -CurrentDeviceUDID "$device"
fi
