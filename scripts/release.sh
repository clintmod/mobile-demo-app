#!/usr/bin/env bash
# Starts a release by tagging the tip of main on GitHub, whatever is checked out here.
# The version comes from pubspec.yaml, so change it in a pull request first.
set -euo pipefail

fail() { echo "$1" >&2; exit 1; }

repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
git fetch --quiet --tags origin main
commit=$(git rev-parse origin/main)
tag=v$(git show "$commit:pubspec.yaml" | sed -nE 's/^version: *([0-9]+\.[0-9]+\.[0-9]+).*/\1/p')

[ -z "$(git tag --list "$tag")" ] || fail "$tag is already released. Raise the version in pubspec.yaml first"
result=$(gh api "repos/$repo/commits/$commit/check-runs?check_name=flutter%20/%20passed" --jq '.check_runs[0].conclusion')
[ "$result" = success ] || fail "The checks on main haven't passed (${result:-not run})"

git tag --annotate "$tag" "$commit" --message "$tag"
git push --quiet origin "$tag" || {
  git tag --delete "$tag" >/dev/null # or the next try would think it's released
  fail "Couldn't push $tag, so nothing was released"
}
echo "Tagged $(git log -1 --format='%h %s' "$commit") as $tag"
echo "https://github.com/$repo/actions/workflows/release.yml"
