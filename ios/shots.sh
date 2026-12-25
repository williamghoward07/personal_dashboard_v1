#!/bin/zsh
# Screenshots of the built app in Demo mode: ios/shots.sh <folder> [route...]. DEVICE, STYLE (light|dark) and SIZE (e.g. accessibility-extra-large) choose the setting.
cd "${0:A:h}"
device=${DEVICE:-iPhone 17e} out=$1; shift; mkdir -p $out
xcrun simctl bootstatus "$device" -b >/dev/null
xcrun simctl ui "$device" appearance ${STYLE:-light}
xcrun simctl ui "$device" content_size ${SIZE:-large}
xcrun simctl install "$device" build/DerivedData/Build/Products/Debug-iphonesimulator/StudyCopilot.app
for route in "$@"; do
  xcrun simctl launch --terminate-running-process "$device" com.williamghoward07.studycopilot -demo -open "$route" >/dev/null
  sleep ${WAIT:-2}
  xcrun simctl io "$device" screenshot "$out/${route//\//-}-${STYLE:-light}${SIZE:+-$SIZE}.png" >/dev/null 2>&1
done
