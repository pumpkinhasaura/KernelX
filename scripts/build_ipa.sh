#!/bin/bash
set -euo pipefail

rm -rf build/
mkdir -p build

echo "Build Started!"
echo

xcodebuild \
  -project lara.xcodeproj \
  -scheme lara \
  -configuration Debug \
  -sdk iphoneos \
  -arch arm64 \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  CODE_SIGN_ENTITLEMENTS="Config/lara.entitlements" \
  archive \
  -archivePath "$PWD/build/lara.xcarchive" 2>&1 | tee build/xcodebuild.log | xcpretty

APP_PATH="$PWD/build/lara.xcarchive/Products/Applications/lara.app"
if [ ! -d "$APP_PATH" ]; then
  echo "Missing app at $APP_PATH"
  exit 1
fi

# Build the TweakCore injection shims as standalone dylibs. TweakCore copies
# them out of the bundle and injects them into mobile processes.
SHIM_SRC="$PWD/TweakCoreShims"
if [ -d "$SHIM_SRC" ]; then
  SHIM_OUT="$APP_PATH/TweakCoreShims"
  mkdir -p "$SHIM_OUT"
  SHIM_SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
  for name in TweakCorePathShim TweakCoreCompat TweakCoreHook TweakCoreAppReg; do
    SHIM_ARC="-fobjc-arc"
    if [ "$name" = "TweakCoreAppReg" ]; then SHIM_ARC="-fno-objc-arc"; fi
    xcrun --sdk iphoneos clang -arch arm64e -miphoneos-version-min=16.0 \
      -isysroot "$SHIM_SDK" -dynamiclib $SHIM_ARC -O2 \
      -framework Foundation \
      "$SHIM_SRC/${name}.m" \
      -o "$SHIM_OUT/${name}.dylib"
  done
  echo "Built TweakCore shims in $SHIM_OUT"
fi
rm -rf "$PWD/build/Payload"
mkdir -p "$PWD/build/Payload"
cp -R "$APP_PATH" "$PWD/build/Payload/"

plutil -replace UIFileSharingEnabled -bool YES "$PWD/build/Payload/lara.app/Info.plist"

if ! command -v ldid >/dev/null 2>&1; then
  echo "ERROR: ldid not installed. Install with: brew install ldid" >&2
  exit 1
fi
ldid -SConfig/lara.entitlements "$PWD/build/Payload/lara.app/lara"
(cd "$PWD/build" && /usr/bin/zip -qry KernelX.ipa Payload)

echo
echo "build successful!"
echo "ipa at: build/KernelX.ipa"
exit 0
