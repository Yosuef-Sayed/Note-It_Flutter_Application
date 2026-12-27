# Build and release

`env/local.json` turns the cloud on (see [SUPABASE.md](SUPABASE.md)); leave the flag out for a build without it.

## Android

```bash
flutter build apk --release --split-per-abi --dart-define-from-file=env/local.json
flutter build appbundle --release --dart-define-from-file=env/local.json
```

Release builds are signed with the upload key described in `android/key.properties` (git-ignored: `storePassword`, `keyPassword`, `keyAlias`, `storeFile`). Without that file they are signed with the debug key and can't be uploaded. **Keep a copy of the key and its password somewhere safe:** Google can replace a lost upload key, but that takes days.

The app id is `com.codejoint.noteit`. Android refuses to install a release build over a debug build, because the signatures differ. Uninstalling deletes everything in the app, so make a backup in the app first.

## iOS

```bash
flutter build ios --release --dart-define-from-file=env/local.json
open ios/Runner.xcworkspace   # Product → Archive
```

Needs an Apple Developer account: a team for the app and the `NoteItWidgets` extension, and the App Group `group.com.codejoint.noteit` for both. Purchases on iOS are written but switched off until there are products in App Store Connect.

## Before a store release

- [ ] Supabase on a paid plan, if a plan with file sync is sold (see its limits in [SUPABASE.md](SUPABASE.md#limits-to-know))
- [ ] The four secrets in Supabase
- [ ] Play Console: subscriptions `noteit_smart` and `noteit_genius`, each with a monthly base plan; licence testers; real-time notifications to `play-notifications`
- [ ] Privacy policy at a public address
- [ ] Data safety form: email address and the content someone chooses to sync, encrypted on the way, deletable in the app; no ads, no tracking, nothing sold
- [ ] Reasons for permissions: microphone (voice notes), camera (scanner), notifications, exact alarms and full-screen alarms (the alarm clock), foreground services (recording, downloads)
- [ ] A new personal Play account needs a closed test with 12 testers for 14 days before production

## Known limits

- iOS can't start recording in the background: shortcuts open the app first. Alarms ring only while the app is alive.
- When the system stops the app while a recording is being processed, it goes on at the next start.
- The most accurate scanner and organizer models need about 12 GB of memory and were not measured on such a phone.
- Backups contain the files that are on the device, not those that are only in the cloud.
