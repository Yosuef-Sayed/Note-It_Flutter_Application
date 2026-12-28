# Store material

| Folder | What it is |
|---|---|
| `play/` | Google Play: `icon_512.png`, and for English and Arabic the texts (`listing.md`), pictures (1080×1920), pictures for tablets (`tablet/`) and the feature graphic (1024×500). `declarations.md` has the answers for the forms Google asks for before a review |
| `brand/` | The logo on light and on dark |
| `appstore/` | App Store: texts, iPhone pictures (1320×2868) and iPad pictures (2064×2752, in `ipad/`). Nothing has been submitted; there is no Apple Developer account yet |
| `portfolio/` | Wide pictures (2400×1600) for a portfolio, a CV or a post |
| `captures/` | The unedited captures the pictures are made from |
| `site/` | The privacy policy and the page about deleting an account. Google Play needs both at a public address |

## The pictures

Every picture shows a capture of the running app with sample content from the demo build (`tool/demo`). On Android the phone's status bar is cut off, because it shows the owner's other apps.

1. Build the demo: `flutter build apk --profile --target-platform android-arm64 --dart-define-from-file=env/local.json -t tool/demo/demo_main.dart`, or `flutter build ios --simulator --debug` with the same last two options.
2. Save captures as `captures/{android,ios,ipad}/{en,ar}/NAME.png`, dark ones as `NAME_dark.png`. The names are in `SCENES` in [compose.py](../tool/store/compose.py).
3. Run `python3 tool/store/compose.py`, or only one kind, for example `… compose.py tablet`. Google Play's tablet pictures use the iPad captures, because the app looks the same on both.

## The pages

The app opens `https://yosuef-sayed.github.io/Note-It_Flutter_Application/privacy.html`. It and [the account deletion page](https://yosuef-sayed.github.io/Note-It_Flutter_Application/delete-account.html) are online since 27 December 2026. GitHub Pages serves the branch `main`: after changing a file in `site/`, copy it there too, next to `index.html`.
