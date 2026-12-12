#!/bin/sh
# Print the app version for HEAD: the latest vX.Y.Z tag, bumped by the Conventional Commit
# subjects merged since it (main squash-merges, so each subject is a PR title):
#   `type!:` or a `BREAKING CHANGE:` footer -> major, `feat` -> minor, `fix` or `perf` -> patch.
# With no tag, the version is the one in pubspec.yaml: CI only tags once RELEASE_TAGGING is on
# (the release job in .github/workflows/flutter-checks.yml). Locally, `git fetch --tags` first.
#
# `scripts/version.sh --bump <range>` prints the bump the commits in <range> call for instead:
# major, minor, patch or none.
set -eu
cd "$(dirname "$0")/.."

# A shallow clone hides the tags and history, so it would silently get the wrong version.
[ "$(git rev-parse --is-shallow-repository)" = false ] ||
  { echo "version.sh needs the full history (fetch-depth: 0 in CI)" >&2; exit 1; }

bump() {
  subjects=$(git log --format=%s "$1")
  if printf '%s\n' "$subjects" | grep -qE '^[a-z]+(\([^)]*\))?!:' ||
    git log --format=%b "$1" | grep -qE '^BREAKING[ -]CHANGE:'; then
    echo major
  elif printf '%s\n' "$subjects" | grep -qE '^feat(\([^)]*\))?:'; then
    echo minor
  elif printf '%s\n' "$subjects" | grep -qE '^(fix|perf)(\([^)]*\))?:'; then
    echo patch
  else
    echo none
  fi
}
if [ "${1:-}" = --bump ]; then
  bump "${2:?usage: version.sh --bump <range>}"
  exit 0
fi

TAG=$(git tag --merged HEAD --sort=-v:refname --list 'v*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1) || true
if [ -z "$TAG" ]; then
  sed -n 's/^version: *\([0-9]*\.[0-9]*\.[0-9]*\).*/\1/p' pubspec.yaml
  exit 0
fi
IFS=. read -r MAJOR MINOR PATCH <<VERSION
${TAG#v}
VERSION
case $(bump "$TAG..HEAD") in
  major) MAJOR=$((MAJOR + 1)) MINOR=0 PATCH=0 ;;
  minor) MINOR=$((MINOR + 1)) PATCH=0 ;;
  patch) PATCH=$((PATCH + 1)) ;;
esac
echo "$MAJOR.$MINOR.$PATCH"
