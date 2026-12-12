#!/bin/sh
# Print the app version for HEAD: the latest vX.Y.Z tag, bumped by the Conventional Commit
# subjects merged since it (main squash-merges, so each subject is a PR title):
#   `type!:` or a `BREAKING CHANGE:` footer -> major, `feat` -> minor, `fix` or `perf` -> patch.
# With no tag yet, the first release is the version in pubspec.yaml. CI tags each release
# (the release job in .github/workflows/flutter-checks.yml); locally, `git fetch --tags` first.
set -eu
cd "$(dirname "$0")/.."

TAG=$(git describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*.[0-9]*' 2>/dev/null) || {
  sed -n 's/^version: *\([0-9]*\.[0-9]*\.[0-9]*\).*/\1/p' pubspec.yaml
  exit 0
}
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
