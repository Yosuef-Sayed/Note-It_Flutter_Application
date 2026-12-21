#!/bin/bash
# Resizes the rendered brand masters into Android and iOS icon sets.
# Run after: flutter test tool/render_brand_assets_test.dart
set -euo pipefail
B=assets/brand
R=android/app/src/main/res
# density:legacy:adaptive (bash 3.2 compatible — no associative arrays)
for spec in mdpi:48:108 hdpi:72:162 xhdpi:96:216 xxhdpi:144:324 xxxhdpi:192:432; do
  d=${spec%%:*}; rest=${spec#*:}; l=${rest%%:*}; a=${rest#*:}
  mkdir -p "$R/mipmap-$d"
  sips -z "$l" "$l" "$B/icon_rounded_1024.png" --out "$R/mipmap-$d/ic_launcher.png" >/dev/null
  sips -z "$a" "$a" "$B/icon_adaptive_fg_432.png" --out "$R/mipmap-$d/ic_launcher_foreground.png" >/dev/null
  sips -z "$a" "$a" "$B/icon_adaptive_mono_432.png" --out "$R/mipmap-$d/ic_launcher_monochrome.png" >/dev/null
done
mkdir -p "$R/mipmap-anydpi-v26"
cat > "$R/mipmap-anydpi-v26/ic_launcher.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
XML
cat > "$R/values/ic_launcher_background.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#5B4CF0</color>
</resources>
XML
# Play Store listing icon (512, rounded).
sips -z 512 512 "$B/icon_rounded_1024.png" --out "$B/play_store_icon_512.png" >/dev/null
# iOS: single universal 1024 icon, opaque (alpha removed via JPEG round-trip).
I=ios/Runner/Assets.xcassets/AppIcon.appiconset
rm -f "$I"/*.png
sips -s format jpeg "$B/icon_ios_1024.png" --out /tmp/noteit_icon.jpg >/dev/null
sips -s format png /tmp/noteit_icon.jpg --out "$I/AppIcon-1024.png" >/dev/null
rm -f /tmp/noteit_icon.jpg
cat > "$I/Contents.json" <<JSON
{
  "images" : [
    { "filename" : "AppIcon-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSON
echo "icons done"
