#!/bin/sh

# This script is used to build the TrollSpeed app and create a tipa file with Xcode.

# Read the version from the existing control file
VERSION=$(./get-version.sh) || exit 1

echo "Using version: $VERSION"

# Set GITHUB_WORKSPACE to home directory if not set
if [ -z "$GITHUB_WORKSPACE" ]; then
    GITHUB_WORKSPACE="$HOME"
fi

# Set THEOS to the correct path
THEOS="$GITHUB_WORKSPACE/theos-roothide"
if [ ! -d "$THEOS" ]; then
    THEOS="$GITHUB_WORKSPACE/theos"
fi

# Build using Xcode (-target avoids destination resolution, which needs an installed simulator runtime)
BUILD_DIR="$PWD/build"
HAS_RUNTIME=0
for d in /Library/Developer/CoreSimulator/Profiles/Runtimes "$HOME/Library/Developer/CoreSimulator/Profiles/Runtimes"; do
    if [ -d "$d" ] && [ -n "$(ls -A "$d" 2>/dev/null)" ]; then
        HAS_RUNTIME=1
    fi
done
XCODEBUILD_EXTRA=""
if [ "$HAS_RUNTIME" -eq 0 ]; then
    echo "No iOS simulator runtime installed: building without Assets.xcassets"
    XCODEBUILD_EXTRA="EXCLUDED_SOURCE_FILE_NAMES=Assets.xcassets"
fi

xcodebuild clean build \
-target TrollSpeed \
-project TrollSpeed.xcodeproj \
-configuration Release \
-sdk iphoneos \
CONFIGURATION_BUILD_DIR="$BUILD_DIR" \
CODE_SIGNING_ALLOWED=NO \
IPHONEOS_DEPLOYMENT_TARGET=16.0 \
THEOS="$THEOS" $XCODEBUILD_EXTRA > build.log 2>&1
BUILD_RC=$?
tail -n 300 build.log | xcpretty
if [ "$BUILD_RC" -ne 0 ]; then
    echo "xcodebuild failed with status $BUILD_RC" >&2
    exit "$BUILD_RC"
fi

chmod 0644 Resources/Info.plist

rm -rf Payload TrollSpeed.tipa
mkdir -p Payload
cp -R "$BUILD_DIR/TrollSpeed.app" Payload/
cp supports/entitlements.plist ./entitlements.plist
rm -rf Payload/TrollSpeed.app/_CodeSignature
if [ "$HAS_RUNTIME" -eq 0 ]; then
    cp supports/Assets.xcassets/github-mark-white.imageset/github-mark-white.png Payload/TrollSpeed.app/ 2>/dev/null || true
fi
codesign --remove-signature Payload/TrollSpeed.app 2>/dev/null || true
ldid -Sentitlements.plist Payload/TrollSpeed.app/TrollSpeed || exit 1
chmod 0644 Payload/TrollSpeed.app/Info.plist
zip -qr TrollSpeed.tipa Payload
mkdir -p packages
mv TrollSpeed.tipa "packages/TrollSpeed+AppIntents16_$VERSION.tipa"
