# Movie Night app

The Movie Night app for **Android** and **iPhone**: the native version of the [Movie Night website](https://alexgodly.github.io/movienight/), with the same accounts and cloud.

**Download:** [latest release](https://github.com/AlexGodly/movienight-app/releases/latest)

- Spin the **wheel** or the **reel**, watch, rate, re-roll
- The **list**, collections and the wheel & queue
- **Leaderboard**, **trophies**, the **crew** and profiles
- **Activity log** with undo / redo
- **Spin notifications** and **in-app updates**

## Build
Platform folders are generated in CI (`flutter create` + `tool/prepare_platforms.py`). Locally:

```sh
flutter create --platforms=android,ios --org com.alexgodly --project-name movienight .
python tool/prepare_platforms.py
flutter run
```

## Versions
`MAJOR.FEATURE.FIX.WEBSITE` — the last number is the website version the app matches (1.0.0.23 = website v23). Stores only take three numbers, so `pubspec.yaml` has `MAJOR.FEATURE.FIX+BUILD`, where BUILD goes up by one every release so each one installs over the last.

## Releases
Pushing to `main` builds Android and iPhone and publishes a GitHub release. Each release bumps the version in `pubspec.yaml`, `lib/src/config.dart` and `.github/workflows/release.yml`, and adds `docs/releases/movienight-app-v<version>.md`.

---
By Alex Godly.
