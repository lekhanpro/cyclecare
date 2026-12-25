# Libraries ship their own consumer rules. Only what they do not cover is here.

# flutter_local_notifications stores scheduled reminders as JSON with Gson.
-keepattributes Signature,*Annotation*,SourceFile,LineNumberTable
-keep class com.dexterous.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
