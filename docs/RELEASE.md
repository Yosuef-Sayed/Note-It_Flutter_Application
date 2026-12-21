# Build, release & store checklist

## Android

```bash
flutter build apk --release --split-per-abi --dart-define-from-file=env/prod.json   # sideload APKs (~64–76 MB each)
flutter build appbundle --release --dart-define-from-file=env/prod.json             # Play Store
```

Release signing reads `android/key.properties` (git-ignored):

```properties
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=/absolute/path/upload-keystore.jks
```

Create the keystore once: `keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`. Without it, release builds are signed with the debug key — **fine for local testing, never upload them.**

Configured: application id `com.yousefsayed.noteit`, minSdk 26, compileSdk 37, R8 + resource shrinking, HTTPS-only network config, backups excluded (private data), microphone foreground service, exact-alarm optional, Quick Settings tile, adaptive + themed icon, Android 12 splash.

## iOS

```bash
flutter build ios --release --dart-define-from-file=env/prod.json
open ios/Runner.xcworkspace   # Product → Archive
```

Configured: bundle id `com.yousefsayed.noteit`, deployment target 16.4, Swift Package Manager, microphone usage string, `audio` background mode, en/ar localizations, App Intent "Start Voice Capture", opaque 1024 icon.

Still required from the account owner: Apple Developer Team + signing certificate & provisioning profile, In-App Purchase capability, App Store Connect app record, privacy manifest review (`PrivacyInfo.xcprivacy` from plugins is aggregated by Xcode; add an app-level one declaring file-timestamp/user-defaults API reasons before submission).

## Store listing checklist

- [ ] Privacy policy URL (data stays on device; optional sync stores text in Supabase; no tracking, no ads).
- [ ] Data safety (Play) / App Privacy (Apple): email (account, optional), user content (optional sync), no data sold, no tracking.
- [ ] Permission explanations: microphone (voice capture), notifications (reminders), exact alarms (on-time reminders).
- [ ] Media Sync product created with a confirmed price in both stores → set `MEDIA_SYNC_PRODUCT_ID` and verify-purchase secrets.
- [ ] Account deletion available in-app (Settings → Account & sync → Delete account).
- [ ] Screenshots from the real app (see `store/`).

## Known limitations

- iOS cannot start microphone recording from the background; Shortcuts/Action Button open the app first.
- If the OS suspends the app mid-processing (iOS especially), the capture resumes on the next launch rather than finishing in the background.
- Model RAM figures are conservative estimates; on-device benchmarks per model were not run in this development session (models were intentionally not downloaded).
- Media upload/download UI for the paid add-on is not implemented yet; the entitlement, storage bucket and policies are.
