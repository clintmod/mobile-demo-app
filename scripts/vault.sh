#!/usr/bin/env bash
# Makes the release secrets and puts them in 1Password, which is the master copy. The only thing
# it needs from you is the two App Store Connect keys. Safe to run again: it skips what's already there.
#
#   vault.sh create CERTIFICATES_KEY.p8 UPLOAD_KEY.p8 ISSUER_ID
#   vault.sh archive
# shellcheck disable=SC2034 # add() reads the fields by name, which shellcheck can't see
set -euo pipefail

vault=mobile-demo
deploy_key=mobile-demo-ci
items=(match android-upload-key certificates-deploy-key app-store-connect app-store-connect-upload)

fail() { echo "$*" >&2; exit 1; }
certificates_repo() { echo "$(gh api user --jq .login)/mobile-certificates"; }
encode() { base64 <"$1" | tr -d '\n'; }

has() {
  local list
  # If this failed quietly, a missing answer would look like a missing item, and make a second one.
  list=$(op item list --vault "$vault" --format json) || fail "Can't list the $vault vault"
  grep -q "\"title\": *\"$1\"" <<<"$list"
}

# add TITLE CATEGORY FIELD...: makes an item from the shell variables named FIELD, then reads it
# back. Values go through the environment because other programs can see a command line.
add() {
  local title=$1 category=$2 field
  shift 2
  (
    for field in "$@"; do export "${field?}"; done
    ruby -rjson -e '
      title, category, *names = ARGV
      fields = names.map do |name|
        field = { id: name, label: name, type: "CONCEALED", value: ENV.fetch(name) }
        name == "password" ? field.merge(purpose: "PASSWORD") : field
      end
      puts JSON.generate(title: title, category: category, fields: fields)
    ' "$title" "$category" "$@"
  ) | op item create --vault "$vault" - >/dev/null

  for field in "$@"; do
    [ "$(op read "op://$vault/$title/$field")" = "${!field}" ] ||
      fail "$title was saved, but $field doesn't match what I sent."
  done
  echo "$title: saved"
}

create_match() {
  op item create --vault "$vault" --category password --title match \
    --generate-password=letters,digits,32 >/dev/null
  echo "match: saved, with a new password"
}

# The keystore only ever exists here for a moment. 1Password keeps it.
create_android_upload_key() {
  local alias=upload password keystore_base64
  password=$(openssl rand -hex 24)
  STOREPASS=$password keytool -genkeypair -keystore "$work/upload.jks" -storepass:env STOREPASS \
    -alias "$alias" -keyalg RSA -keysize 4096 -validity 10000 -dname "CN=mobile-demo-flutter" 2>"$work/keytool.log" ||
    fail "keytool failed: $(cat "$work/keytool.log")"
  keystore_base64=$(encode "$work/upload.jks")
  add android-upload-key PASSWORD password alias keystore_base64
}

# Read-only, and only for the certificates repo
create_certificates_deploy_key() {
  local private_key
  ssh-keygen -q -t ed25519 -N '' -C "$deploy_key" -f "$work/deploy"
  private_key=$(cat "$work/deploy")
  gh repo deploy-key add "$work/deploy.pub" --title "$deploy_key" --repo "$(certificates_repo)"
  add certificates-deploy-key API_CREDENTIAL private_key
}

# TITLE KEY_FILE ISSUER_ID
create_app_store_connect() {
  local title=$1 key_file=$2 issuer_id=$3 name key_id key_base64
  if ! [ -f "$key_file" ] || [ -z "$issuer_id" ]; then
    fail "$title needs a key file and the issuer ID. See: mise run vault --help"
  fi
  openssl pkey -in "$key_file" -noout 2>/dev/null || fail "$key_file isn't a private key."
  name=$(basename "$key_file" .p8)
  key_id=${name#AuthKey_} # Apple puts the ID in the file name
  key_base64=$(encode "$key_file")
  add "$title" API_CREDENTIAL key_id issuer_id key_base64
}

create() {
  op vault list >/dev/null ||
    fail "Can't reach 1Password. In the app, turn on Settings > Developer > Integrate with 1Password CLI."
  op vault get "$vault" >/dev/null 2>&1 || op vault create "$vault" >/dev/null

  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT

  has match || create_match
  has android-upload-key || create_android_upload_key
  has certificates-deploy-key || create_certificates_deploy_key
  has app-store-connect || create_app_store_connect app-store-connect "$1" "$3"
  has app-store-connect-upload || create_app_store_connect app-store-connect-upload "$2" "$3"

  op run --env-file=fastlane/secrets.env --env-file=fastlane/certificates.env -- true # fails if any reference doesn't work
  echo "Everything is in the $vault vault."
}

archive() {
  local item id
  for id in $(gh repo deploy-key list --repo "$(certificates_repo)" --json id,title \
    --jq ".[] | select(.title == \"$deploy_key\").id"); do
    gh repo deploy-key delete "$id" --repo "$(certificates_repo)"
  done
  for item in "${items[@]}"; do
    if has "$item"; then op item delete "$item" --vault "$vault" --archive; fi
  done
}

case "${1:-}" in
  create) create "${2:-}" "${3:-}" "${4:-}" ;;
  archive) archive ;;
  *) fail "Usage: $0 create CERTIFICATES_KEY.p8 UPLOAD_KEY.p8 ISSUER_ID | archive" ;;
esac
