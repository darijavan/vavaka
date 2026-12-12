#!/bin/sh
# Checks scripts/version.sh against a throwaway repository. CI runs it with the tests.
set -eu
REPO=$(mktemp -d)
trap 'rm -rf "$REPO"' EXIT
mkdir "$REPO/scripts"
cp "$(dirname "$0")/version.sh" "$REPO/scripts/"
cd "$REPO"
git init -q
git config user.email test@example.com
git config user.name test
printf 'version: 1.0.0+1\n' > pubspec.yaml
commit() { git commit -q --allow-empty -m "$1" ${2:+-m "$2"}; }
expect() {
  got=$(sh scripts/version.sh)
  [ "$got" = "$1" ] || { echo "after '$(git log -1 --format=%s)': want $1, got $got" >&2; exit 1; }
}
bumps() {
  got=$(sh scripts/version.sh --bump "$1")
  [ "$got" = "$2" ] || { echo "--bump $1: want $2, got $got" >&2; exit 1; }
}

commit 'feat: first'; expect 1.0.0  # no tag: pubspec's version
commit 'feat: second'; expect 1.0.0 # still no tag: still pubspec's version
bumps HEAD~1..HEAD minor
git tag v1.0.0;       expect 1.0.0  # nothing since the tag
commit 'docs: words'; expect 1.0.0
bumps HEAD~1..HEAD none
bumps HEAD..HEAD none
commit 'fix(ui): bug' '* feat: a commit squashed into the fix'; expect 1.0.1
commit 'perf: faster'; expect 1.0.1
bumps HEAD~1..HEAD patch
commit 'feat(data): prayers'; expect 1.1.0
git tag v1.1.0
commit 'fix: other'; expect 1.1.1
commit 'refactor!: drop thing'; expect 2.0.0
bumps HEAD~2..HEAD major
git tag v2.0.0
git tag v9.0.0-rc1;   expect 2.0.0  # pre-release tags are ignored
commit 'chore: deps' 'BREAKING CHANGE: needs iOS 18'; expect 3.0.0
commit 'feature: not a type'; expect 3.0.0
echo "version.sh: all checks passed"
