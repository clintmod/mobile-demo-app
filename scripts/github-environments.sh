#!/usr/bin/env bash
# Creates the two environments the release needs. Safe to run again.
#   signing: only the main branch can use it
#   store:   the same, and you must approve each release
set -euo pipefail

repo=$(gh repo view --json nameWithOwner --jq .nameWithOwner)
me=$(gh api user --jq .id)
main_only='"deployment_branch_policy": {"protected_branches": false, "custom_branch_policies": true}'

create() {
  local name=$1 settings=$2
  gh api --method PUT "repos/$repo/environments/$name" --input - <<<"$settings" >/dev/null
  if ! gh api "repos/$repo/environments/$name/deployment-branch-policies" \
    --jq '.branch_policies[].name' | grep -qx main; then
    gh api --method POST "repos/$repo/environments/$name/deployment-branch-policies" -f name=main >/dev/null
  fi
  echo "$repo: $name is ready"
}

create signing "{$main_only}"
create store "{$main_only, \"reviewers\": [{\"type\": \"User\", \"id\": $me}]}"
