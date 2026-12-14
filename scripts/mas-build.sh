#!/usr/bin/env bash
# Builds the Mac App Store package: build/mas/MindfulnessTimer-<version>-<build>.pkg
# (universal binary, sandboxed, signed for the store).
#
#   MAS_TEAM=ABCDE12345 MAS_PROFILE=path/to/profile.provisionprofile ./scripts/mas-build.sh
#
# MAS_TEAM                team id; MAS_PROFILE: a Mac App Store provisioning profile for the bundle id
# MAS_KEYCHAIN            optional keychain holding the identities below
# MAS_APP_IDENTITY        default "Apple Distribution"
# MAS_INSTALLER_IDENTITY  default "3rd Party Mac Developer Installer"
# MAS_BUILD               build number, default the UTC minute (YYYYMMDDHHMM) so each upload is newer
set -euo pipefail
cd "$(dirname "$0")/.."

: "${MAS_TEAM:?set MAS_TEAM}" "${MAS_PROFILE:?set MAS_PROFILE}"
PLIST=Resources/Info.plist
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$PLIST")"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$PLIST")"
BUILD="${MAS_BUILD:-$(date -u +%Y%m%d%H%M)}"
APP_IDENTITY="${MAS_APP_IDENTITY:-Apple Distribution}"
INSTALLER_IDENTITY="${MAS_INSTALLER_IDENTITY:-3rd Party Mac Developer Installer}"
KEYCHAIN=()
[ -n "${MAS_KEYCHAIN:-}" ] && KEYCHAIN=(--keychain "$MAS_KEYCHAIN")
OUT=build/mas
APP="$OUT/Mindfulness Timer.app"
ARCHS=(--arch arm64 --arch x86_64)

swift build -c release --product MindfulnessTimer "${ARCHS[@]}"
BIN_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"

rm -rf "$OUT"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/MindfulnessTimer" "$APP/Contents/MacOS/MindfulnessTimer"
cp "$PLIST" "$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD" "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
cp "$MAS_PROFILE" "$APP/Contents/embedded.provisionprofile"
xattr -cr "$APP"
# The store refuses files only their owner can read (error 90255).
chmod -R go-w,a+rX "$APP"

ENTITLEMENTS="$OUT/MindfulnessTimer.mas.entitlements"
cp Resources/MindfulnessTimer.entitlements "$ENTITLEMENTS"
/usr/libexec/PlistBuddy \
  -c "Add :com.apple.application-identifier string $MAS_TEAM.$BUNDLE_ID" \
  -c "Add :com.apple.developer.team-identifier string $MAS_TEAM" "$ENTITLEMENTS"
codesign --force --sign "$APP_IDENTITY" ${KEYCHAIN[@]+"${KEYCHAIN[@]}"} --entitlements "$ENTITLEMENTS" "$APP"
codesign --verify --strict "$APP"
lipo -archs "$APP/Contents/MacOS/MindfulnessTimer"

PKG="$OUT/MindfulnessTimer-$VERSION-$BUILD.pkg"
productbuild --component "$APP" /Applications --sign "$INSTALLER_IDENTITY" ${KEYCHAIN[@]+"${KEYCHAIN[@]}"} "$PKG"
echo "Package: $PKG"
