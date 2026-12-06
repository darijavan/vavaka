#!/bin/sh
# Xcode Cloud runs this after cloning: install the pinned Flutter and generate
# the files Xcode needs (Generated.xcconfig, the plugin Swift package).
set -eu
cd "$CI_PRIMARY_REPOSITORY_PATH"

FLUTTER_VERSION=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)
git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$HOME/flutter"
export PATH="$HOME/flutter/bin:$PATH"

flutter precache --ios
flutter analyze
flutter test
# Same build number scheme as scripts/testflight.sh: Unix time only goes up, whichever path builds.
flutter build ios --config-only --release --build-number="$(date +%s)"
