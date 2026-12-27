#!/bin/bash
# Resizes the rendered brand masters into Android and iOS icon sets.
# Run after: flutter test tool/render_brand_assets_test.dart
set -euo pipefail
B=assets/brand
R=android/app/src/main/res
# density:legacy:adaptive (bash 3.2 compatible - no associative arrays)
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
    <background android:drawable="@drawable/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
XML
# Same colours as BrandTilePainter.gradient.
cat > "$R/drawable/ic_launcher_background.xml" <<XML
<?xml version="1.0" encoding="utf-8"?>
<shape xmlns:android="http://schemas.android.com/apk/res/android" android:shape="rectangle">
    <gradient android:angle="315" android:startColor="#6B5EF2" android:endColor="#5244D5"/>
</shape>
XML
# Play Store listing icon: a full square, Google Play rounds it.
sips -z 512 512 "$B/icon_ios_1024.png" --out "$B/play_store_icon_512.png" >/dev/null
# iOS: one 1024 icon for each look of the home screen, without transparency.
I=ios/Runner/Assets.xcassets/AppIcon.appiconset
T=$(mktemp -d)
rm -f "$I"/*.png
for look in "" -dark -tinted; do
  sips -s format jpeg -s formatOptions 100 "$B/icon_ios${look/-/_}_1024.png" --out "$T/icon.jpg" >/dev/null
  sips -s format png "$T/icon.jpg" --out "$I/AppIcon${look}-1024.png" >/dev/null
done
rm -rf "$T"
cat > "$I/Contents.json" <<JSON
{
  "images" : [
    { "filename" : "AppIcon-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "dark" } ], "filename" : "AppIcon-dark-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" },
    { "appearances" : [ { "appearance" : "luminosity", "value" : "tinted" } ], "filename" : "AppIcon-tinted-1024.png", "idiom" : "universal", "platform" : "ios", "size" : "1024x1024" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
JSON
echo "icons done"
