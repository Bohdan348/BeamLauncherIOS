#!/bin/zsh
set -euo pipefail

cd "$(dirname "$0")"
rm -rf build

xcodebuild \
  -project BeamLauncherIOS.xcodeproj \
  -scheme BeamLauncherIOS \
  -configuration Release \
  -sdk iphoneos \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  clean build

mkdir -p build/Payload
cp -R build/DerivedData/Build/Products/Release-iphoneos/BeamLauncherIOS.app build/Payload/
(cd build && zip -qry BeamLauncherIOS-unsigned.ipa Payload)

echo "Готово: $(pwd)/build/BeamLauncherIOS-unsigned.ipa"
