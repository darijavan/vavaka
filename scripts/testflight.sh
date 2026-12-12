#!/bin/sh
# Build the iOS and macOS apps and upload both to TestFlight from this Mac.
#
# One-time setup:
#   1. App Store Connect > Users and Access > Integrations > Keys: create a key
#      with the App Manager role and download AuthKey_<KEY_ID>.p8.
#   2. Move it to ~/.appstoreconnect/private_keys/ (altool looks there).
#   3. Sign in to Xcode (Settings > Accounts) with the team's Apple ID so
#      automatic signing can create the distribution and Mac installer
#      certificates and profiles (needs the Account Holder or Admin role).
#
# CI runs this for each push to main that changes the app, once set up; see the upload-testflight job in
# .github/workflows/flutter-checks.yml. There no one is signed in to Xcode, so ASC_KEY_PATH
# names the .p8 file and xcodebuild signs with the key (which then needs the Admin role).
#
# Usage: ASC_KEY_ID=... ASC_ISSUER_ID=... [ASC_KEY_PATH=...] scripts/testflight.sh
set -eu
: "${ASC_KEY_ID:?set ASC_KEY_ID to the App Store Connect API key ID}"
: "${ASC_ISSUER_ID:?set ASC_ISSUER_ID to the App Store Connect issuer ID}"

cd "$(dirname "$0")/.."
git diff --quiet HEAD || { echo "commit your changes first, so the build matches a commit" >&2; exit 1; }

PINNED=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)
[ -n "$PINNED" ] || { echo "no flutter version in .fvmrc" >&2; exit 1; }
flutter --version --machine | grep -qF "\"frameworkVersion\": \"$PINNED\"" ||
  { echo "Flutter $PINNED (from .fvmrc) is required; switch with: fvm global $PINNED" >&2; exit 1; }

flutter analyze
flutter test

TEAM=64K67G42D2
IOS=build/ios/ipa
MAC=build/macos/release
rm -rf "$IOS" "$MAC"  # altool gets exactly one file per platform
mkdir -p "$IOS" "$MAC"
# Build numbers must keep increasing (on macOS, across versions too); Unix time only goes up.
BUILD=$(date +%s)
VERSION=$(scripts/version.sh)

# Without ASC_KEY_PATH, xcodebuild signs with the account signed in to Xcode.
set -- -quiet -allowProvisioningUpdates
if [ -n "${ASC_KEY_PATH:-}" ]; then
  set -- "$@" -authenticationKeyPath "$ASC_KEY_PATH" \
    -authenticationKeyID "$ASC_KEY_ID" -authenticationKeyIssuerID "$ASC_ISSUER_ID"
fi

# Both platforms are archived and exported with xcodebuild (not `flutter build ipa`, which
# can't sign with an API key). Signing is passed here for both, so the macOS project can stay
# ad-hoc signed for local runs.
flutter build ios --config-only --release --build-name="$VERSION" --build-number="$BUILD" \
  --dart-define=APP_VERSION="$VERSION"
flutter build macos --config-only --release --build-name="$VERSION" --build-number="$BUILD" \
  --dart-define=APP_VERSION="$VERSION"
for platform in ios macos; do
  out=$IOS; [ $platform = macos ] && out=$MAC
  xcodebuild "$@" -workspace $platform/Runner.xcworkspace -scheme Runner -configuration Release \
    -destination "generic/platform=$([ $platform = ios ] && echo iOS || echo macOS)" \
    -archivePath "$out/Vavaka.xcarchive" archive \
    DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic CODE_SIGN_IDENTITY="Apple Development"
done
# The plugins' resource bundles (privacy manifests from Swift packages) keep the archive's
# development signature: the export re-signs the app and its frameworks but not them, and
# App Store Connect rejects that (ITMS-90284). Bundles without code (as the iOS build already
# ships them) drop their signatures, and the app's distribution signature seals them as resources.
for bundle in "$MAC"/Vavaka.xcarchive/Products/Applications/*.app/Contents/Resources/*.bundle; do
  if [ -e "$bundle" ] && [ ! -e "$bundle/Contents/MacOS" ]; then
    codesign --remove-signature "$bundle"
    rm -rf "$bundle/Contents/_CodeSignature"
  fi
done
# One export options file serves both platforms.
cat > build/ExportOptions.plist <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>method</key><string>app-store-connect</string>
  <key>teamID</key><string>$TEAM</string>
  <key>signingStyle</key><string>automatic</string>
</dict></plist>
PLIST
for out in "$IOS" "$MAC"; do
  xcodebuild "$@" -exportArchive -archivePath "$out/Vavaka.xcarchive" \
    -exportOptionsPlist build/ExportOptions.plist -exportPath "$out"
done

# Upload only once both platforms have built.
for pkg in "$IOS"/*.ipa "$MAC"/*.pkg; do
  xcrun altool --upload-package "$pkg" --api-key "$ASC_KEY_ID" --api-issuer "$ASC_ISSUER_ID"
done
