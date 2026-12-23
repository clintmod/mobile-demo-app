# mobile-demo-flutter

A tiny Flutter app that ships through the shared pipelines in [mobile-workflows](https://github.com/clintmod/mobile-workflows). The app shows its own build number, build time and commit, so you can trace what's on the phone back to the code.

## The point

All of this app's CI is three short files. Everything else is shared.

| File | When it runs |
|---|---|
| [check.yml](.github/workflows/check.yml) | Every pull request, and again on `main` after the merge |
| [release.yml](.github/workflows/release.yml) | When someone tags `main` with a version, like `v1.0.1` |
| [promote.yml](.github/workflows/promote.yml) | When someone sends a tested version to the public stores |

The build and upload steps are [shared Fastlane lanes](https://github.com/clintmod/mobile-workflows/blob/main/fastlane/Fastfile), so they run the same on a laptop as in CI. All this app keeps is its ID and where its certificates live. Its [Fastfile](fastlane/Fastfile) is two lines.

## Trying it

```sh
mise install       # Ruby, Java and Flutter, at the versions this app uses
mise run setup     # gems and Flutter packages
mise run check     # what a pull request runs: format, analysis, tests
flutter run
```

[mise](https://mise.jdx.dev) installs the tools and runs the tasks. Both are in [mise.toml](mise.toml).

mise can't install Xcode. The version CI uses is in [.xcode-version](.xcode-version), so use the same one if you build for iOS.

Every tool and library is pinned, and the libraries have checksums. Dependabot opens the updates for everything except Ruby, Java, Flutter and Xcode, which I update by hand. After one that touches Gradle, run `mise run checksums` on its branch, or the Android build will refuse the new files.

The checksum list also lets the dependency scan see the Android libraries. The known vulnerabilities we accept, all in build tools, are in [osv-scanner.toml](android/gradle/osv-scanner.toml) with a reason and an end date.

## Releasing

1. Raise the version in `pubspec.yaml` in a pull request, and merge it.
2. Run `mise run release`. It tags `main`, and the tag starts the release.
3. Read the MobSF reports saved with the run, then approve the upload. The iOS files are deleted after that, because this repo is public and they show the name on the certificate.

To send that build to the public stores, run `mise run promote v1.0.2`. It doesn't rebuild anything. This demo stays in beta, so its `production` environment has no store logins.

Only a `v*` tag can use the signing keys, only an admin can create one, and the pipeline refuses a tag that isn't on `main`.

To connect your own store accounts, see [docs/setup.md](docs/setup.md).
