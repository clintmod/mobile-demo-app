# mobile-demo-app

A tiny Flutter app that ships through the shared pipelines in [mobile-workflows](https://github.com/clintmod/mobile-workflows). The app shows its own build number, build time and commit, so you can trace what's on the phone back to the code.

## The point

All of this app's CI is two short files. Everything else is shared.

| File | When it runs |
|---|---|
| [check.yml](.github/workflows/check.yml) | Every pull request |
| [release.yml](.github/workflows/release.yml) | When someone presses the button |

The build and upload steps are Fastlane lanes in [fastlane/Fastfile](fastlane/Fastfile), so they run the same on a laptop as in CI.

## Trying it

```sh
rite setup   # gems and Flutter packages
rite check   # what a pull request runs: format, analysis, tests
flutter run
```

[rite](https://github.com/clintmod/rite) is a task runner. The commands behind each task are in [Ritefile.yml](Ritefile.yml).

To connect your own store accounts, see [docs/setup.md](docs/setup.md).
