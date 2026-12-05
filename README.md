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

## Make the voices
The app's own voices are made on GitHub and published as releases of this repository (`audio-hays`, `audio-souer`, `audio-gilbert`, `audio-af_heart`, `audio-af_bella`, `audio-bf_emma`, `audio-am_michael`). The app's updater ignores them.

1. On GitHub open Actions, Voices, "Run workflow", choose `all` and run it. It takes about a day of GitHub's free time, in about 130 parts.
2. If some parts fail or run out of time, run it again: finished books are skipped.
3. To add one voice later, run it with that voice's name, for example `af_heart`.

Books can be heard in the app as each part finishes. Until a book has been made for a computer voice, the app says it is not ready and the phone reads instead. The recordings of people play right away; their letters light up as `people` parts finish. A push that changes tool/voices/ only makes a short sample (the `voice-samples` download of that run) and publishes nothing.

See the 20-phase plan: [docs/PLAN.md](docs/PLAN.md).
