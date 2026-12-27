# Store material

| Folder | What it is |
|---|---|
| `play/` | Google Play: `icon_512.png`, and for English and Arabic the texts (`listing.md`), pictures (1080×1920) and the feature graphic (1024×500) |
| `appstore/` | App Store: texts and pictures (1320×2868). Nothing has been submitted; there is no Apple Developer account yet |
| `portfolio/` | Wide pictures (2400×1600) for a portfolio, a CV or a post |
| `captures/` | The unedited captures the pictures are made from |
| `site/` | The privacy policy and the page about deleting an account. Google Play needs both at a public address |

## The pictures

Every picture shows a capture of the running app with sample content from the demo build (`tool/demo`). On Android the phone's status bar is cut off, because it shows the owner's other apps.

1. Build the demo: `flutter build apk --profile --target-platform android-arm64 --dart-define-from-file=env/local.json -t tool/demo/demo_main.dart`, or `flutter build ios --simulator --debug` with the same last two options.
2. Save captures as `captures/{android,ios}/{en,ar}/NAME.png`, dark ones as `NAME_dark.png`. The names are in `SCENES` in [compose.py](../tool/store/compose.py).
3. Run `python3 tool/store/compose.py`.

The iPad needs its own pictures (2064×2752) before an App Store submission. They haven't been made.

## The pages

The app opens `https://yosuef-sayed.github.io/Note-It_Flutter_Application/privacy.html`. Copy the two files from `site/` next to `index.html` on the branch GitHub Pages serves (`main`). Until then that link leads nowhere.
