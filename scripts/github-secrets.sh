#!/usr/bin/env bash
# Asks for each release secret and saves it to its GitHub environment.
# Passwords are checked where possible, never printed, and never put on a command line.
#
#   github-secrets.sh android KEYSTORE
#   github-secrets.sh ios KEY_FILE.p8
#   github-secrets.sh remove
set -euo pipefail

signing=(ANDROID_KEYSTORE_BASE64 ANDROID_KEYSTORE_PASSWORD ANDROID_KEY_ALIAS ANDROID_KEY_PASSWORD
  MATCH_PASSWORD MATCH_GIT_BASIC_AUTHORIZATION)
store=(ASC_KEY_ID ASC_ISSUER_ID ASC_KEY_P8 PLAY_JSON_KEY)

fail() { echo "$*" >&2; exit 1; }

# save ENVIRONMENT NAME: reads the value from stdin
save() { gh secret set "$2" --env "$1"; }

# ask PROMPT: puts what you type in $answer. "hidden" as a second argument turns off the echo.
ask() {
  if [ "${2:-}" = hidden ]; then
    read -rsp "$1: " answer; echo
  else
    read -rp "$1: " answer
  fi
  [ -n "$answer" ] || fail "Nothing entered, so I stopped."
}

android() {
  local keystore=$1 password
  [ -f "$keystore" ] || fail "No keystore at $keystore. Run: rite keystore"
  ask "Keystore password" hidden
  password=$answer
  STOREPASS=$password keytool -list -keystore "$keystore" -alias upload -storepass:env STOREPASS >/dev/null 2>&1 ||
    fail "That password doesn't open $keystore, or it has no key named upload."

  base64 <"$keystore" | tr -d '\n' | save signing ANDROID_KEYSTORE_BASE64
  printf '%s' "$password" | save signing ANDROID_KEYSTORE_PASSWORD
  printf '%s' "$password" | save signing ANDROID_KEY_PASSWORD
  printf '%s' upload | save signing ANDROID_KEY_ALIAS
}

ios() {
  local key_file=$1 match_password token user key_id issuer
  [ -f "$key_file" ] || fail "No API key file at '$key_file'. Run: rite secrets:ios P8=/path/to/AuthKey.p8"
  openssl pkey -in "$key_file" -noout 2>/dev/null || fail "$key_file isn't a private key."
  user=$(gh api user --jq .login)

  # Ask for everything first, so stopping halfway saves nothing.
  ask "match password" hidden; match_password=$answer
  ask "Read-only token for the certificates repo" hidden; token=$answer
  ask "API key ID"; key_id=$answer
  ask "API issuer ID"; issuer=$answer

  printf '%s' "$match_password" | save signing MATCH_PASSWORD
  printf '%s' "$user:$token" | base64 | tr -d '\n' | save signing MATCH_GIT_BASIC_AUTHORIZATION
  printf '%s' "$key_id" | save store ASC_KEY_ID
  printf '%s' "$issuer" | save store ASC_ISSUER_ID
  base64 <"$key_file" | tr -d '\n' | save store ASC_KEY_P8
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

case "${1:-}" in
  android) android "${2:-}" ;;
  ios) ios "${2:-}" ;;
  remove) remove_from signing "${signing[@]}"; remove_from store "${store[@]}" ;;
  *) fail "Usage: $0 android KEYSTORE | ios KEY_FILE.p8 | remove" ;;
esac
