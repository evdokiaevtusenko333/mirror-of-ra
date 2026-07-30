# Mirror of Ra

Flutter puzzle game with a native business/web bootstrap for Android.

## Android identity

- Application ID: `com.mirrrrros.booker.tree`
- Display name: `Mirror of Ra`
- Version name/code: `2.0` / `2`

The game stays mounted for the entire process lifetime. The business layer
paints a loader or WebView above it without disposing the game's state.

The worker endpoint, Adjust token and embedded WebView URL/check strings are
stored together in an XSalsa20 vault inside the C++ library. Flutter requests
them through the native FFI exports `c1`, `c6` and `c7`. Release builds
additionally use Dart obfuscation, R8 class repackaging/resource shrinking and
the OLLVM `sobf`, `sub` and `split` passes.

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

Without the native vault variables a local debug build intentionally opens the
game. To exercise the worker flow, pass `CFG_VAULT_BLOB`, `CFG_XSALSA_KEY` and
`CFG_XSALSA_NONCE` as environment variables before the Flutter build.

Release builds are configured in `codemagic.yaml`. Create the Codemagic
variable group `mirror_of_ra_secrets` and add these values as protected
variables; no plaintext credentials are stored in the repository:

- `MYAPP_RELEASE_KEYSTORE_BASE64`
- `MYAPP_RELEASE_STORE_PASSWORD`
- `MYAPP_RELEASE_KEY_ALIAS`
- `MYAPP_RELEASE_KEY_PASSWORD`
- `CFG_XSALSA_KEY`
- `CFG_XSALSA_NONCE`
- `OLLVM_TOOLCHAIN_TOKEN`

The Codemagic artifact contains the signed APK/AAB, `SHA256SUMS` and Flutter
obfuscation symbols. It does not create a GitHub Release.
