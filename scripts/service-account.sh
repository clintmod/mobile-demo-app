#!/usr/bin/env bash
# Lets the release tasks read 1Password without Touch ID, so scripts and agents can run them.
# It uses a 1Password service account that can only read the mobile-demo vault. The token is
# kept in the macOS Keychain, where anything running as you can read it.
#
#   service-account.sh create
#   service-account.sh remove
#   service-account.sh run FILE COMMAND...   runs COMMAND with the secrets listed in FILE
set -euo pipefail

vault=mobile-demo
name=mobile-demo-automation # the service account, and the Keychain item
security=/usr/bin/security

fail() { echo "$*" >&2; exit 1; }
saved_token() { "$security" find-generic-password -a "$name" -s "$name" -w 2>/dev/null; }

create() {
  local token
  if saved_token >/dev/null; then echo "The token is already in the Keychain."; return; fi
  # This one step is done as you, so 1Password asks for Touch ID.
  token=$(env -u OP_SERVICE_ACCOUNT_TOKEN op service-account create "$name" --vault "$vault:read_items" --raw)
  [[ $token =~ ^ops_[A-Za-z0-9_=-]+$ ]] || fail "1Password didn't return a token. Check for a $name service account on 1Password.com."
  # Through stdin, because other programs can see a command line
  printf 'add-generic-password -U -a %s -s %s -w %s\n' "$name" "$name" "$token" | "$security" -i >/dev/null || true
  [ "$(saved_token)" = "$token" ] ||
    fail "The Keychain didn't save the token. Revoke $name on 1Password.com, then try again."
  OP_SERVICE_ACCOUNT_TOKEN=$token op vault get "$vault" >/dev/null ||
    fail "The token is saved, but it can't read the $vault vault."
  echo "Saved. mise run certificates and mise run secrets won't ask for Touch ID now."
}

remove() {
  if saved_token >/dev/null; then
    "$security" delete-generic-password -a "$name" -s "$name" >/dev/null 2>&1
  fi
  echo "The token is off this Mac. To revoke it, delete the $name service account on 1Password.com, under Developer."
}

# Without a token in the environment or the Keychain, op falls back to Touch ID.
run() {
  local token
  [ $# -gt 1 ] || fail "Usage: $0 run FILE COMMAND..."
  local file=$1
  shift
  if [ -z "${OP_SERVICE_ACCOUNT_TOKEN:-}" ] && token=$(saved_token); then
    export OP_SERVICE_ACCOUNT_TOKEN=$token
  fi
  # COMMAND gets the secrets, but not the token that can read the whole vault.
  exec op run --env-file="$file" -- env -u OP_SERVICE_ACCOUNT_TOKEN "$@"
}

case "${1:-}" in
  create) create ;;
  remove) remove ;;
  run) shift; run "$@" ;;
  *) fail "Usage: $0 create | remove | run FILE COMMAND..." ;;
esac
