# Note It! release shrinking rules.
# Plugins ship their own consumer rules; these cover reflection/JNI entry
# points that R8 cannot see.

# Flutter embedding
-keep class io.flutter.** { *; }
-dontwarn io.flutter.embedding.**

# JNI-backed native AI runtimes (whisper.cpp, ffmpeg-kit used for audio conversion)
-keep class com.antonkarpenko.ffmpegkit.** { *; }
-keep class com.arthenica.** { *; }
-keepclasseswithmembernames class * { native <methods>; }

# Notifications: scheduled notifications are deserialized with Gson.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*

# Play Billing
-keep class com.android.vending.billing.** { *; }

# Our own platform channel code
-keep class com.yousefsayed.noteit.** { *; }
