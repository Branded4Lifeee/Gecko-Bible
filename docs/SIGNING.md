# Signing key

Android only updates an app when the new APK is signed with the same key. Set this up once and your highlights and notes survive updates.

**Keep the key file and password somewhere safe and private. If either is lost, the app can never be updated again. Never commit the key.**

## 1. Make the key (on a computer with Java)

    keytool -genkeypair -v -keystore gecko-release.keystore -alias gecko -keyalg RSA -keysize 2048 -validity 10000

Choose a password when asked, and use the same one if asked for a key password. The alias must be `gecko`.

## 2. Turn the file into text

- Windows PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("gecko-release.keystore")) | Set-Clipboard`
- macOS: `base64 -i gecko-release.keystore | pbcopy`
- Linux: `base64 -w0 gecko-release.keystore`

## 3. Add two secrets on GitHub

Repository, Settings, Secrets and variables, Actions, New repository secret:

| Name | Value |
|---|---|
| ANDROID_KEYSTORE_BASE64 | the text from step 2 |
| ANDROID_KEYSTORE_PASSWORD | your password |

## 4. Build

Run the Build workflow again. Uninstall the old app one last time (copy a backup of your marks first), then install the new APK. Later builds install over it, as long as the version number in `pubspec.yaml` does not go down.
