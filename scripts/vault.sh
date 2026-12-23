#!/usr/bin/env bash
# Puts the release secrets in 1Password, which is the master copy. Safe to run again:
# it skips the items that are already there.
#
#   vault.sh create KEYSTORE KEY_FILE.p8 ISSUER_ID
#   vault.sh archive
set -euo pipefail

vault=mobile-demo
certificates_repo=mobile-certificates
items=(match app-store-connect android-upload-key certificates-token)

fail() { echo "$*" >&2; exit 1; }
encode() { base64 <"$1" | tr -d '\n'; }

has() { op item list --vault "$vault" --format json | grep -q "\"title\": *\"$1\""; }

# ask PROMPT: puts what you type in $answer, without showing it
ask() {
  read -rsp "$1: " answer; echo
  [ -n "$answer" ] || fail "Nothing entered, so I stopped."
}

# add TITLE CATEGORY: makes an item from "field=value" lines on stdin, then reads it back.
# Values go through stdin because other programs can see a command line.
add() {
  local title=$1 category=$2 lines line
  lines=$(cat)
  ruby -rjson -e '
    fields = STDIN.each_line(chomp: true).map do |line|
      name, value = line.split("=", 2)
      field = { id: name, label: name, type: "CONCEALED", value: value }
      name == "password" ? field.merge(purpose: "PASSWORD") : field
    end
    puts JSON.generate(title: ARGV[0], category: ARGV[1], fields: fields)
  ' "$title" "$category" <<<"$lines" | op item create --vault "$vault" - >/dev/null

  while IFS= read -r line; do
    [ "$(op read "op://$vault/$title/${line%%=*}")" = "${line#*=}" ] ||
      fail "$title was saved, but ${line%%=*} doesn't match what I sent."
  done <<<"$lines"
  echo "$title: saved"
}

create_match() {
  op item create --vault "$vault" --category password --title match \
    --generate-password=letters,digits,32 >/dev/null
  echo "match: saved, with a new password"
}

create_app_store_connect() {
  local key_file=$1 issuer=$2 name key_id
  if ! [ -f "$key_file" ] || [ -z "$issuer" ]; then
    fail "Run: rite vault P8=/path/to/AuthKey_ID.p8 ISSUER=your-issuer-id"
  fi
  openssl pkey -in "$key_file" -noout 2>/dev/null || fail "$key_file isn't a private key."
  name=$(basename "$key_file" .p8)
  key_id=${name#AuthKey_} # Apple puts the ID in the file name
  add app-store-connect API_CREDENTIAL <<<"key_id=$key_id
issuer_id=$issuer
key_base64=$(encode "$key_file")"
}

create_android_upload_key() {
  local keystore=$1
  [ -f "$keystore" ] || fail "No keystore at $keystore. Run: rite keystore"
  ask "Password you chose for the Android keystore"
  STOREPASS=$answer keytool -list -keystore "$keystore" -alias upload -storepass:env STOREPASS >/dev/null 2>&1 ||
    fail "That password doesn't open $keystore."
  add android-upload-key PASSWORD <<<"password=$answer
alias=upload
keystore_base64=$(encode "$keystore")"
}

create_certificates_token() {
  local user status
  user=$(gh api user --jq .login)
  echo "Make a GitHub token at https://github.com/settings/personal-access-tokens/new"
  echo "  Repository access: only $certificates_repo"
  echo "  Permissions: Contents, Read-only"
  ask "Token"
  status=$(printf 'header = "Authorization: Bearer %s"\n' "$answer" |
    curl -sS -K - -o /dev/null -w '%{http_code}' "https://api.github.com/repos/$user/$certificates_repo")
  [ "$status" = 200 ] || fail "GitHub says that token can't read $certificates_repo (HTTP $status)."
  add certificates-token API_CREDENTIAL <<<"token=$answer
basic_auth=$(printf '%s' "$user:$answer" | base64 | tr -d '\n')"
}

create() {
  op vault list >/dev/null ||
    fail "Can't reach 1Password. In the app, turn on Settings > Developer > Integrate with 1Password CLI."
  op vault get "$vault" >/dev/null 2>&1 || op vault create "$vault" >/dev/null

  has match || create_match
  has app-store-connect || create_app_store_connect "$2" "$3"
  has android-upload-key || create_android_upload_key "$1"
  has certificates-token || create_certificates_token

  op run --env-file=fastlane/secrets.env -- true # fails if any reference doesn't work
  echo "Everything is in the $vault vault."
}

archive() {
  local item
  for item in "${items[@]}"; do
    if has "$item"; then op item delete "$item" --vault "$vault" --archive; fi
  done
}

case "${1:-}" in
  create) create "${2:-}" "${3:-}" "${4:-}" ;;
  archive) archive ;;
  *) fail "Usage: $0 create KEYSTORE KEY_FILE.p8 ISSUER_ID | archive" ;;
esac
