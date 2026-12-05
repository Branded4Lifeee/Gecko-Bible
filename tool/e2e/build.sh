#!/bin/bash
# Builds two copies of the app that update from this machine instead of GitHub:
# serve/ holds the current version as a release, old.apk is an earlier one.
set -euo pipefail
here=http://10.0.2.2:8000 # the host, as seen from the emulator

sed -i "s#const releasesAddress = 'https://github.com/GhostKrampus/Gecko-Bible/releases';#const releasesAddress = '$here/releases';#" lib/update/updates.dart
grep -q "$here/releases" lib/update/updates.dart
sed -i "s#^REPOSITORY = .*#REPOSITORY = \"$here\"#" tool/release_info.py
version=$(sed -n 's/^version: \([0-9.]*\)+.*/\1/p' pubspec.yaml)
build=$(sed -n 's/^version: [0-9.]*+\([0-9]*\)/\1/p' pubspec.yaml)

flutter build apk --release
release=serve/releases/download/v$version
mkdir -p "$release"
cp build/app/outputs/flutter-apk/app-release.apk "$release/gecko-bible.apk"
python3 tool/release_info.py "v$version" "$release"
echo "$version $build" > serve/expected.txt

sed -i 's/^version: .*/version: 0.0.1+1/' pubspec.yaml
sed -i "s/^const appVersion = .*/const appVersion = '0.0.1';/; s/^const appBuild = .*/const appBuild = 1;/" lib/app_info_screen.dart
flutter build apk --release
cp build/app/outputs/flutter-apk/app-release.apk old.apk
