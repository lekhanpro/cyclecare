# Libraries ship their own consumer rules. Only what they do not cover is here.

# flutter_local_notifications stores scheduled reminders as JSON with Gson.
-keepattributes Signature,*Annotation*,SourceFile,LineNumberTable
-keep class com.dexterous.** { *; }
# Both the token and its subclasses, or R8 drops the type inside the angle
# brackets and the phone cannot put reminders back after a restart (it did in
# 3.0.0). tool/ci/verify_apk.sh looks for this.
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken { *; }
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
