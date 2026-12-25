#!/bin/zsh
# Builds Study Copilot for the simulator (`ios/build.sh`), or runs the app's tests (`ios/build.sh test`). One build at a time on this Mac.
cd "${0:A:h}"
until mkdir /tmp/ios-ship-build.lock 2>/dev/null; do sleep 2; done
trap 'rmdir /tmp/ios-ship-build.lock 2>/dev/null' EXIT
log=build/xcodebuild.log; mkdir -p build
xcodebuild -project StudyCopilot.xcodeproj -scheme StudyCopilot -derivedDataPath build/DerivedData -destination "platform=iOS Simulator,name=${DEVICE:-iPhone 17e}" ${1:-build} > $log 2>&1
rc=$?
grep -E "error:|warning: .*(StudyKit|/App/|/Widget/|/Share/)|\*\* |✘|Test run with" $log | grep -v "appintentsmetadataprocessor" | sort -u | head -60
exit $rc
