#!/bin/sh
# Print the app version for HEAD: the latest vX.Y.Z tag, bumped by the Conventional Commit
# subjects merged since it (main squash-merges, so each subject is a PR title):
#   `type!:` or a `BREAKING CHANGE:` footer -> major, `feat` -> minor, `fix` or `perf` -> patch.
# With no tag yet, the first release is the version in pubspec.yaml. CI tags each release
# (the release job in .github/workflows/flutter-checks.yml); locally, `git fetch --tags` first.
set -eu
cd "$(dirname "$0")/.."

# A shallow clone hides the tags and history, so it would silently get the wrong version.
[ "$(git rev-parse --is-shallow-repository)" = false ] ||
  { echo "version.sh needs the full history (fetch-depth: 0 in CI)" >&2; exit 1; }
TAG=$(git tag --merged HEAD --sort=-v:refname --list 'v*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$' | head -n 1) || true
if [ -z "$TAG" ]; then
  sed -n 's/^version: *\([0-9]*\.[0-9]*\.[0-9]*\).*/\1/p' pubspec.yaml
  exit 0
fi
IFS=. read -r MAJOR MINOR PATCH <<VERSION
${TAG#v}
VERSION
SUBJECTS=$(git log --format=%s "$TAG..HEAD")
if printf '%s\n' "$SUBJECTS" | grep -qE '^[a-z]+(\([^)]*\))?!:' ||
  git log --format=%b "$TAG..HEAD" | grep -qE '^BREAKING[ -]CHANGE:'; then
  MAJOR=$((MAJOR + 1)) MINOR=0 PATCH=0
elif printf '%s\n' "$SUBJECTS" | grep -qE '^feat(\([^)]*\))?:'; then
  MINOR=$((MINOR + 1)) PATCH=0
elif printf '%s\n' "$SUBJECTS" | grep -qE '^(fix|perf)(\([^)]*\))?:'; then
  PATCH=$((PATCH + 1))
fi
echo "$MAJOR.$MINOR.$PATCH"
