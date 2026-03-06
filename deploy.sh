#!/bin/bash
set -e
DEVICES=(
  "67F5C1D4-2545-55F8-92DD-8221EDA46798"
  "17D0B150-1805-58B2-B9F7-EBE4FD509612"
)
SCHEME="Cipher"
BUNDLE="com.ginnypix.cipher"
DERIVED="/Users/winston/Library/Developer/Xcode/DerivedData/Cipher-cipher"
APP_PATH="$DERIVED/Build/Products/Debug-iphoneos/Cipher.app"

echo "🔨 Building $SCHEME..."
xcodebuild -project /Users/winston/Git/cipher/Cipher.xcodeproj \
  -target "$SCHEME" -configuration Debug -sdk iphoneos \
  -derivedDataPath "$DERIVED" \
  -allowProvisioningUpdates 2>&1 | grep -E "error:|Compiling|Linking|BUILD"

for DEVICE in "${DEVICES[@]}"; do
  echo "📲 Installing → $DEVICE"
  xcrun devicectl device install app \
    --device "$DEVICE" \
    "$APP_PATH" 2>&1 | tail -1
  xcrun devicectl device process launch \
    --device "$DEVICE" \
    "$BUNDLE" 2>&1 | tail -1
done
echo "✅ Done!"
