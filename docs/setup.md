# Connecting the store accounts

Pull request checks work without any of this. You only need it for `release.yml`. Do iOS and Android in either order; the release form has separate checkboxes for building and uploading each one. Android can be built, signed and attested before you have a Play account; only the upload needs one.

## 1. GitHub

Run `rite github`. It creates two environments that only `main` can use:

| Environment | Holds | Approval |
|---|---|---|
| `signing` | Certificates and the upload key | No |
| `store` | Store logins | Yes, by you |

Then save the secrets. Each task asks for what it needs, so nothing ends up in your shell history:

- `rite secrets:android` after `rite keystore`. It checks the password before saving anything.
- `rite secrets:ios P8=/path/to/AuthKey.p8` after the iOS steps below.
- `gh secret set PLAY_JSON_KEY --env store < key.json` once the Play service account exists.

`rite secrets:remove` deletes them all.

## 2. iOS

1. **Register the app ID** `com.clintmod.mobiledemo` at [developer.apple.com](https://developer.apple.com/account/resources/identifiers/list).
2. **Create the app** in [App Store Connect](https://appstoreconnect.apple.com/apps) with that ID. The name has to be unique in the whole store.
3. **Make an API key** under Users and Access → Integrations, with the App Manager role. The `.p8` file downloads only once.
4. **Create a private repo** named `mobile-certificates`, then run `bundle exec fastlane match appstore`. It makes the certificate and profile, encrypts them, and pushes them there.
5. **Make a read-only token** for that repo: a fine-grained token with Contents set to Read.
6. **Add yourself** to an internal testing group in TestFlight.

| Secret | Environment | Value |
|---|---|---|
| `MATCH_PASSWORD` | signing | The password you chose in step 4 |
| `MATCH_GIT_BASIC_AUTHORIZATION` | signing | `printf '%s' 'USERNAME:TOKEN' \| base64` |
| `ASC_KEY_ID`, `ASC_ISSUER_ID` | store | Shown next to the API key |
| `ASC_KEY_P8` | store | The `.p8` file, as base64 |

## 3. Android

1. **Create the app** in [Play Console](https://play.google.com/console) with the package name `com.clintmod.mobiledemo`.
2. **Make the upload key:** `rite keystore`. Back up the file.
3. **Add the signing secrets,** then run the release with only `android` ticked. Download the `android` artifact.
4. **Upload that AAB by hand** to Internal testing and accept Play App Signing. Google wants the first one done in the browser.
5. **Make a service account** in Google Cloud, turn on the Google Play Android Developer API, and create a JSON key.
6. **Invite the service account's email** in Play Console under Users and permissions. Give it this app only, with permission to release to testing tracks.

| Secret | Environment | Value |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | signing | The `.jks` file, as base64 |
| `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` | signing | The password from step 2 (the same for both) |
| `ANDROID_KEY_ALIAS` | signing | `upload` |
| `PLAY_JSON_KEY` | store | The contents of the JSON file |

**Uploads arrive as drafts.** Until the app has been released once, Play accepts nothing else, so press Release in the console. After that, change the default in the `upload` lane to `completed`.
