# Gecko Bible

English study Bible with Hebrew, Aramaic and Greek subtext that can be switched on or off.

Offline reader with 181 books ([list](docs/BOOKS.md)), original-language subtext, study tools, maps, reading plans, notes and one search across all of it. Start with [HANDOFF.md](HANDOFF.md).

## Get the Android app
[Download the latest version](https://github.com/GhostKrampus/Gecko-Bible/releases/latest/download/gecko-bible.apk) on an Android phone and open the file. What changed in each version: [CHANGELOG.md](CHANGELOG.md).

A short tour on first launch shows how to use everything; replay it from Today, under More.

Home screen widgets (verse of the day, continue reading, today's reading) come in three looks. Choose one in the app under Today, More, Home screen widgets, or hold an empty spot on the home screen, choose Widgets, then Gecko Bible.

## Publish a version
1. Raise the version in `pubspec.yaml`, and `appVersion` and `appBuild` in `lib/app_info_screen.dart`. The build number must always go up.
2. Add that version at the top of `CHANGELOG.md`. This is the text people see before updating.
3. Push to `main` and wait for the Build to pass.
4. On GitHub open Actions, Build, "Run workflow", tick "Publish this version for everyone" and run it. (Pushing a tag such as `v0.14.0` does the same.)

The workflow signs the APK and publishes the release. Installed apps notice it within a day of being opened with internet, and can download and install it themselves.

See the 20-phase plan: [docs/PLAN.md](docs/PLAN.md).
