# Keep FocusOra manifest-declared components used by the Big timer path.
-keep class com.anshumank.focusora.FocusOraApplication { *; }
-keep class com.anshumank.focusora.BigTimerProgressReceiver { *; }

# Keep flutter_local_notifications Android receivers and their reflected entry points.
-keep class com.dexterous.flutterlocalnotifications.** { *; }

# Preserve generic signatures and annotations used by Gson TypeToken reflection.
# flutter_local_notifications v19+ also ships Gson consumer rules; these
# explicit app rules protect the scheduled-notification serialization path.
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.** { *; }
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
