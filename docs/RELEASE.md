# Build and release

`env/local.json` turns the cloud on (see [SUPABASE.md](SUPABASE.md)); leave the flag out for a build without it.

## Android

```bash
flutter build apk --release --split-per-abi --dart-define-from-file=env/local.json
flutter build appbundle --release --dart-define-from-file=env/local.json
```

Release builds are signed with the upload key described in `android/key.properties` (git-ignored: `storePassword`, `keyPassword`, `keyAlias`, `storeFile`). Without that file they are signed with the debug key and can't be uploaded. **Keep a copy of the key and its password somewhere safe:** Google can replace a lost upload key, but that takes days.

The app id is `com.codejoint.noteit`, from the app's earlier name. An app id can't change without becoming another app. Android refuses to install a build over one signed with another key, and uninstalling deletes everything in the app. To update a phone that has an earlier build signed with this computer's debug key, sign the release the same way:

```bash
flutter build apk --release --target-platform android-arm64 --dart-define-from-file=env/local.json --android-project-arg=localInstall=true
```

Moving that phone to the store version later needs a backup in the app, an uninstall and a restore.

Plugins add permissions and open receivers of their own. The manifest takes back those the app doesn't need, and `test/platform/android_manifest_test.dart` keeps it that way. After updating a plugin, look at the merged manifest again.

## iOS

```bash
flutter build ios --release --dart-define-from-file=env/local.json
open ios/Runner.xcworkspace   # Product → Archive
```

Needs an Apple Developer account: a team for the app and the `NautaWidgets` extension, and the App Group `group.com.codejoint.noteit` for both. Purchases on iOS are written but switched off until there are products in App Store Connect.

## Before a store release

- [ ] Supabase on a paid plan, if a plan with file sync is sold (see its limits in [SUPABASE.md](SUPABASE.md#limits-to-know))
- [x] The four secrets in Supabase
- [x] Play Console: subscriptions `nauta_smart` and `nauta_genius`, each with an active `monthly` and `yearly` base plan and prices per country; real-time notifications to `play-notifications`; privacy policy address
- [ ] A promo code, if there is to be one ([what Google allows](SUPABASE.md#promo-codes))
- [ ] Buy a plan with a licence tester account (Play Console → Settings → License testing)
- [x] Privacy policy and account deletion page at a public address (`store/site`, see [store/README.md](../store/README.md))
- [x] Data safety form: email address and the content someone chooses to sync, encrypted on the way, deletable in the app; no ads, no tracking, nothing sold
- [x] Internal testing: 2.0.0 (24), released on 28 December 2026
- [ ] Declarations for advertising ID, full-screen intent and foreground services ([answers](../store/play/declarations.md))
- [ ] Closed testing: send 2.0.0 (24) for review. Countries, testers and notes are saved
- [ ] A new personal Play account needs a closed test with 12 testers for 14 days before production

Google Play keeps release notes only in languages the listing has, English and Arabic here.

The texts, pictures and icon for both stores are in [store](../store/README.md).

## Known limits

- The first iOS build after an Android build can stop with "To increase your app's minimum platform version". Run it again.
- iOS can't start recording in the background: shortcuts open the app first. Alarms ring only while the app is alive.
- When the system stops the app while a recording is being processed, it goes on at the next start.
- The most accurate scanner and organizer models need about 12 GB of memory and were not measured on such a phone.
- Backups contain the files that are on the device, not those that are only in the cloud.
