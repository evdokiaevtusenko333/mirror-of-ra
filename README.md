# Book of Scarab

Flutter puzzle game with a native business/web bootstrap for Android.

## Android identity

- Application ID: `com.bookingger.scrabeus.chillyy`
- Display name: `Book of Scarab`
- Version name/code: `2.0` / `2`

The game stays mounted for the entire process lifetime. The business layer
paints a loader or WebView above it without disposing the game's state.

The worker endpoint is an explicit `WORKER_ENDPOINT` Dart build variable.
The Adjust token is supplied through `ADJUST_APP_TOKEN`, with the provided app
token used as the default. Release builds use Flutter symbol splitting and the
standard Android R8 minifier/resource shrinker.

R8 renames and repackages eligible Android classes into the `x` namespace.
`MainActivity`, `NativeBridgeValues` and manifest components retain stable
names where JNI or Android component loading requires them.

## Local verification

```sh
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Without `WORKER_ENDPOINT`, a local debug build opens the game. A reviewed HTTPS
endpoint can be supplied explicitly with
`--dart-define=WORKER_ENDPOINT=https://example.com`.

Release builds are configured in `codemagic.yaml`. Create the Codemagic
variable group `book_of_scarab_signing` and add these values as protected
variables; no plaintext credentials are stored in the repository:

- `MYAPP_RELEASE_KEYSTORE_BASE64`
- `MYAPP_RELEASE_STORE_PASSWORD`
- `MYAPP_RELEASE_KEY_ALIAS`
- `MYAPP_RELEASE_KEY_PASSWORD`

The Codemagic artifact contains the signed APK/AAB, `SHA256SUMS` and Flutter
obfuscation symbols. It does not create a GitHub Release.
