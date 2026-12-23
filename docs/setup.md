# Connecting the store accounts

**These tasks set up this demo app.** For another app, copy `scripts/` and change the names in it, or create the three environments and add the secrets in the tables below by hand.

Pull request checks work without any of this. You only need it for `release.yml`. Do iOS and Android in either order. To leave one out, set `ios`, `android`, `upload-ios` or `upload-android` to `false` in `release.yml`. Android can be built, signed and attested before you have a Play account; only the upload needs one.

## 1. GitHub

In [mobile-workflows](https://github.com/clintmod/mobile-workflows), run `mise run setup-app OWNER/APP flutter`. It protects `main`, so changes need a pull request and a green `flutter / passed` check. It also lets only admins create `v*` tags, stops anyone from moving or deleting one, and creates three environments that only those tags can use:

| Environment | Holds | Approval |
|---|---|---|
| `signing` | Certificates and the upload key | No |
| `beta` | Store logins, for TestFlight and Play internal testing | Yes, by you |
| `production` | Store logins, for the public stores. `mise run secrets` leaves it empty on purpose, so this demo can't go public by accident | Yes, by you |

**Before you give anyone else write access,** set `required_approving_review_count` to 1 in its `scripts/setup-app.sh` and run it again. Merging needs no approval today, because GitHub doesn't let you approve your own pull request, and a release runs what's on `main` with the signing keys.

1Password holds the master copy of every secret, and GitHub gets its own copy from there. That way a release doesn't need 1Password to be up, and each GitHub job still sees only its own environment. You need the [1Password CLI](https://developer.1password.com/docs/cli/get-started/) with the app integration turned on.

After steps 1 to 4 for iOS below, run these in order:

| Command | What it does |
|---|---|
| `mise run vault --certificates-key A.p8 --upload-key B.p8 --issuer ID` | Puts the secrets in a `mobile-demo` vault. It makes the `match` password, the Android upload key and a read-only deploy key for `mobile-certificates` |
| `mise run certificates` | Makes the iOS certificate and profile, and pushes them, encrypted, to `mobile-certificates` |
| `mise run secrets` | Copies everything to GitHub |

**To run these from a script or an agent,** run `mise run service-account` once, after `mise run vault`. 1Password approves one terminal session at a time, so without it you get a Touch ID prompt for nearly every command. It makes a service account that can only read the `mobile-demo` vault and keeps its token in the macOS Keychain. Anything running as you can then read these secrets without asking. `mise run vault` still uses your own login, because it writes. To undo it, run `mise run service-account:remove`, then delete the service account on 1Password.com.

`fastlane/secrets.env` lists what GitHub gets, and `certificates.env` what `mise run certificates` uses. They hold references, not values, so they're safe to commit. `mise run secrets:remove` and `mise run vault:archive` undo the last and first steps.

## 2. iOS

1. **Register the app ID** `com.clintmod.mobiledemo` at [developer.apple.com](https://developer.apple.com/account/resources/identifiers/list).
2. **Create the app** in [App Store Connect](https://appstoreconnect.apple.com/apps) with that ID. The name has to be unique in the whole store.
3. **Make two API keys** under Users and Access → Integrations. Each `.p8` file downloads only once.
   - **App Manager role,** for `mise run certificates`. It can make certificates and release apps, so it stays in 1Password.
   - **Developer role,** for GitHub. It can upload a build, but can't sign or release one.
4. **Create a private repo** named `mobile-certificates`. `mise run certificates` fills it.
5. **Add yourself** to an internal testing group in TestFlight.

| Secret | Environment | Value |
|---|---|---|
| `MATCH_PASSWORD` | signing | Made by `mise run vault` |
| `MATCH_GIT_PRIVATE_KEY` | signing | The deploy key made by `mise run vault` |
| `ASC_KEY_ID`, `ASC_ISSUER_ID` | beta | Shown next to the Developer key |
| `ASC_KEY_P8` | beta | Its `.p8` file, as base64 |
| `HIDE_FROM_LOGS` | signing | Optional. The name on your certificate, so the public logs don't show it. Set it with `gh secret set HIDE_FROM_LOGS --env signing`, which asks for the value |

## 3. Android

1. **Create the app** in [Play Console](https://play.google.com/console) with the package name `com.clintmod.mobiledemo`.
2. **Save the secrets** as in section 1. `mise run vault` makes the upload key.
3. **Build it:** run a release with `upload-android: false`. Download the `android` artifact.
4. **Upload that AAB by hand** to Internal testing and accept Play App Signing. Google wants the first one done in the browser.
5. **Make a service account** in Google Cloud, turn on the Google Play Android Developer API, and create a JSON key.
6. **Invite the service account's email** in Play Console under Users and permissions. Give it this app only, with permission to release to testing tracks.

| Secret | Environment | Value |
|---|---|---|
| `ANDROID_KEYSTORE_BASE64` | signing | The `.jks` file, as base64 |
| `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_PASSWORD` | signing | Made by `mise run vault` (the same for both) |
| `ANDROID_KEY_ALIAS` | signing | `upload` |
| `PLAY_JSON_KEY` | beta | The contents of the JSON file. Set it with `gh secret set PLAY_JSON_KEY --env beta < key.json` |

**Uploads arrive as drafts.** Until the app has been released once, Play accepts nothing else, so press Release in the console. After that, set `play-release-status: completed` in `release.yml`.
