# Releasing Andy

## 1. Create your release key (once, keep it forever)

Every update on Google Play must be signed with the same key. Make it on
your own computer and back the file up somewhere safe; if it is lost you
cannot update the app.

```bash
keytool -genkey -v -keystore ~/andy-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias andy
```

Then create `android/key.properties` (it is git-ignored, never commit it):

```
storeFile=/home/you/andy-release.jks
storePassword=your-store-password
keyAlias=andy
keyPassword=your-key-password
```

Without this file, release builds are signed with the debug key: fine for
installing on your own phone, not accepted by Google Play.

Note: an app signed with a new key cannot be installed over one signed
with the old key. Uninstall the old one first (make a backup in Settings,
then restore it).

## 2. Build

For Google Play (an app bundle):

```bash
flutter build appbundle --release
```

For sideloading an APK:

```bash
flutter build apk --release --split-per-abi
```

iPhone builds need a Mac with Xcode: `flutter build ipa`.

## 3. Before each release

- Bump `version:` in `pubspec.yaml` and `appVersion` in `lib/version.dart`.
- `flutter analyze` and `flutter test` must both be clean.
- Update `CHANGELOG.md`.
