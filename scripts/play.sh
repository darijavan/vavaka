#!/bin/sh
# Build the Android app bundle and upload it to a Google Play track from this machine.
#
# One-time setup:
#   1. Create an upload key (keep it and its passwords safe, outside the repo):
#        keytool -genkey -v -keystore ~/vavaka-upload.jks -keyalg RSA -keysize 2048 \
#          -validity 10000 -alias upload
#      and write android/key.properties (gitignored):
#        storeFile=/Users/<you>/vavaka-upload.jks
#        storePassword=...
#        keyAlias=upload
#        keyPassword=...
#   2. Google Cloud console: create a service account in a project with the
#      Google Play Android Developer API enabled, add a JSON key, and keep the
#      file outside the repo. Play Console > Users and permissions: invite the
#      service account's email with release rights for the app.
#   3. Google rejects API uploads until the app has a release: build the first bundle with
#      `flutter build appbundle --release` and upload
#      build/app/outputs/bundle/release/app-release.aab by hand in Play Console.
#
# CI runs this for each push to main that changes the app, once set up; see the upload-play job in
# .github/workflows/flutter-checks.yml.
#
# Usage: PLAY_SERVICE_ACCOUNT=path/to/key.json [PLAY_TRACK=internal] [PLAY_STATUS=completed] scripts/play.sh
# PLAY_TRACK: internal, alpha (closed testing), beta (open testing) or production.
# PLAY_STATUS: completed rolls the release out; use draft while the app itself is still a draft.
set -eu
: "${PLAY_SERVICE_ACCOUNT:?set PLAY_SERVICE_ACCOUNT to the service account JSON key file}"
TRACK=${PLAY_TRACK:-internal}
STATUS=${PLAY_STATUS:-completed}
PACKAGE=com.darijavan.vavaka

cd "$(dirname "$0")/.."
git diff --quiet HEAD || { echo "commit your changes first, so the build matches a commit" >&2; exit 1; }
[ -f android/key.properties ] || { echo "android/key.properties is missing; see the setup above" >&2; exit 1; }

PINNED=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)
[ -n "$PINNED" ] || { echo "no flutter version in .fvmrc" >&2; exit 1; }
flutter --version --machine | grep -qF "\"frameworkVersion\": \"$PINNED\"" ||
  { echo "Flutter $PINNED (from .fvmrc) is required; switch with: fvm global $PINNED" >&2; exit 1; }

flutter analyze
flutter test

# Version codes must keep increasing; Unix time only goes up.
# ponytail: Play caps version codes at 2100000000, which Unix time passes in 2036.
BUILD=$(date +%s)
VERSION=$(scripts/version.sh)
flutter build appbundle --release --build-name="$VERSION" --build-number="$BUILD" \
  --dart-define=APP_VERSION="$VERSION"
AAB=build/app/outputs/bundle/release/app-release.aab

# Sign a JWT with the service account key and trade it for an access token.
b64url() { openssl base64 -A | tr '+/' '-_' | tr -d '='; }
KEY=$(mktemp)
trap 'rm -f "$KEY"' EXIT
trap 'exit 1' INT TERM HUP  # so the EXIT trap removes the key in every shell
jq -r .private_key "$PLAY_SERVICE_ACCOUNT" > "$KEY"
NOW=$(date +%s)
HEADER=$(printf '{"alg":"RS256","typ":"JWT"}' | b64url)
CLAIMS=$(jq -cn --arg iss "$(jq -r .client_email "$PLAY_SERVICE_ACCOUNT")" --argjson now "$NOW" \
  '{iss: $iss, scope: "https://www.googleapis.com/auth/androidpublisher",
    aud: "https://oauth2.googleapis.com/token", iat: $now, exp: ($now + 3600)}' | b64url)
SIGNATURE=$(printf '%s.%s' "$HEADER" "$CLAIMS" | openssl dgst -sha256 -sign "$KEY" | b64url)
# Print the response, or show it on stderr and fail; jq -e then stops the script on an error.
call() { out=$(curl -sS --fail-with-body "$@") || { echo "$out" >&2; return 1; }; printf '%s' "$out"; }
TOKEN=$(call https://oauth2.googleapis.com/token \
  --data-urlencode grant_type=urn:ietf:params:oauth:grant-type:jwt-bearer \
  --data-urlencode "assertion=$HEADER.$CLAIMS.$SIGNATURE" | jq -er .access_token)

# One edit: upload the bundle, point the track at it, commit.
API=https://androidpublisher.googleapis.com/androidpublisher/v3/applications/$PACKAGE/edits
api() { call -H "Authorization: Bearer $TOKEN" "$@"; }
EDIT=$(api -X POST "$API" | jq -er .id)
CODE=$(api -X POST -H 'Content-Type: application/octet-stream' --data-binary @"$AAB" \
  "https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/$PACKAGE/edits/$EDIT/bundles?uploadType=media" |
  jq -er .versionCode)
jq -n --arg track "$TRACK" --arg version "$CODE" --arg status "$STATUS" \
  '{track: $track, releases: [{versionCodes: [$version], status: $status}]}' |
  api -X PUT -H 'Content-Type: application/json' --data-binary @- "$API/$EDIT/tracks/$TRACK" > /dev/null
api -X POST "$API/$EDIT:commit" > /dev/null
echo "Uploaded $VERSION, version code $CODE, to the $TRACK track ($STATUS)."
