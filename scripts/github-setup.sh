#!/usr/bin/env bash
# Protects main and creates the two environments the release needs. Safe to run again.
#   main:    changes need a pull request and a green check. Nobody can force-push or delete it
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

ruleset="Protect main"
id=$(gh api "repos/$repo/rulesets" --jq ".[] | select(.name == \"$ruleset\").id")
if [ -n "$id" ]; then method=PUT; else method=POST; fi
# 15368 is GitHub Actions, so nothing else can report the check as passed.
# No approvals: GitHub doesn't let you approve your own pull request. A team should ask for one.
gh api --method "$method" "repos/$repo/rulesets${id:+/$id}" --input - >/dev/null <<JSON
{
  "name": "$ruleset", "target": "branch", "enforcement": "active",
  "conditions": {"ref_name": {"include": ["~DEFAULT_BRANCH"], "exclude": []}},
  "rules": [
    {"type": "deletion"},
    {"type": "non_fast_forward"},
    {"type": "pull_request", "parameters": {
      "required_approving_review_count": 0, "dismiss_stale_reviews_on_push": false,
      "require_code_owner_review": false, "require_last_push_approval": false,
      "required_review_thread_resolution": true, "allowed_merge_methods": ["squash"]}},
    {"type": "required_status_checks", "parameters": {
      "strict_required_status_checks_policy": false,
      "required_status_checks": [{"context": "flutter / passed", "integration_id": 15368}]}}
  ]
}
JSON
echo "$repo: main is protected"
