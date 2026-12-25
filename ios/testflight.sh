#!/bin/zsh
# Archives Study Copilot and uploads it to TestFlight (`ios/testflight.sh`), or only archives it (`ios/testflight.sh archive`).
# Needs the paid team in Xcode and the app's page in App Store Connect. Every upload gets a higher build number.
set -e
cd "${0:A:h}"
out=build/testflight; mkdir -p $out
until mkdir /tmp/ios-ship-build.lock 2>/dev/null; do sleep 2; done
trap 'rmdir /tmp/ios-ship-build.lock 2>/dev/null' EXIT
# The tests again, optimised like the build being shipped. A compiler fault once broke only that.
swift test --package-path StudyKit -c release -Xswiftc -enable-testing --scratch-path StudyKit/.build/optimised --quiet
number=$(date -u +%Y%m%d%H%M)
xcodebuild -project StudyCopilot.xcodeproj -scheme StudyCopilot -configuration Release -derivedDataPath build/DerivedData -destination 'generic/platform=iOS' \
  -archivePath $out/StudyCopilot.xcarchive -allowProvisioningUpdates CURRENT_PROJECT_VERSION=$number archive -quiet
[ "$1" = archive ] && { echo "Archived build $number."; exit; }
plutil -create xml1 $out/options.plist
plutil -insert method -string app-store-connect $out/options.plist
plutil -insert destination -string upload $out/options.plist
xcodebuild -exportArchive -archivePath $out/StudyCopilot.xcarchive -exportOptionsPlist $out/options.plist -exportPath $out/export -allowProvisioningUpdates
echo "Uploaded build $number. Apple takes a few minutes to process it, then it shows in TestFlight."
