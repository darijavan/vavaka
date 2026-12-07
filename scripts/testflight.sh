#!/bin/sh
# Build the iOS app and upload it to TestFlight from this Mac.
#
# One-time setup:
#   1. App Store Connect > Users and Access > Integrations > Keys: create a key
#      with the App Manager role and download AuthKey_<KEY_ID>.p8.
#   2. Move it to ~/.appstoreconnect/private_keys/ (altool looks there).
#   3. Sign in to Xcode (Settings > Accounts) with the team's Apple ID so
#      automatic signing can create the distribution certificate and profile.
#
# Usage: ASC_KEY_ID=... ASC_ISSUER_ID=... scripts/testflight.sh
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

rm -rf build/ios/ipa  # altool gets exactly one .ipa
# TestFlight needs each build of a version numbered higher than the last; Unix time only goes up.
flutter build ipa --release --build-number="$(date +%s)"

xcrun altool --upload-package build/ios/ipa/*.ipa \
  --api-key "$ASC_KEY_ID" --api-issuer "$ASC_ISSUER_ID"
