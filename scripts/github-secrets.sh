#!/usr/bin/env bash
# Copies the release secrets from the environment to GitHub. `mise run secrets` fills the
# environment from 1Password first.
#
#   github-secrets.sh save
#   github-secrets.sh remove
set -euo pipefail

signing=(ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD
  MATCH_PASSWORD MATCH_GIT_PRIVATE_KEY)
beta=(ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_P8)
by_hand=(PLAY_JSON_KEY HIDE_FROM_LOGS) # set with `gh secret set`. See docs/setup.md

fail() { echo "$*" >&2; exit 1; }

# save_to ENVIRONMENT NAME...: the value goes through stdin, so it's never on a command line
save_to() {
  local environment=$1 name
  shift
  for name in "$@"; do
    printf '%s' "${!name}" | gh secret set "$name" --env "$environment"
  done
}

# remove_from ENVIRONMENT NAME...: skips the ones that aren't there
remove_from() {
  local environment=$1 name existing
  shift
  existing=$(gh secret list --env "$environment" --json name --jq '.[].name')
  for name in "$@"; do
    if grep -qx "$name" <<<"$existing"; then
      gh secret delete "$name" --env "$environment"
    fi
  done
}

save() {
  local name
  for name in "${signing[@]}" "${beta[@]}"; do # check them all before saving any
    [ -n "${!name:-}" ] || fail "$name is empty. Run this through: mise run secrets"
    case "${!name}" in op://*) fail "$name is still a 1Password reference. Run this through: mise run secrets" ;; esac
  done
  save_to signing "${signing[@]}"
  save_to beta "${beta[@]}"
}

case "${1:-}" in
  save) save ;;
  remove) remove_from signing "${signing[@]}" "${by_hand[@]}"; remove_from beta "${beta[@]}" "${by_hand[@]}" ;;
  *) fail "Usage: $0 save | remove" ;;
esac
