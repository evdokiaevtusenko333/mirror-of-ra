# MainActivity is part of the exported JNI symbol, and NativeBridgeValues is
# resolved by its exact binary name from C++. Everything else remains eligible
# for R8 shrinking, optimization, renaming and package repacking.
-keepnames class com.mirrrrros.booker.tree.MainActivity
-keepclassmembers class com.mirrrrros.booker.tree.MainActivity {
    native <methods>;
}
-keep,allowoptimization class com.mirrrrros.booker.tree.NativeBridgeValues {
    public static <methods>;
}

# These classes implement a Binder protocol owned by Google Play. Their AIDL
# descriptor must remain com.google.android.finsky.externalreferrer.*; changing
# it makes Play reject every Install Referrer transaction.
-keep class com.android.installreferrer.** { *; }
-keep interface com.android.installreferrer.** { *; }
-keep class com.google.android.finsky.externalreferrer.** { *; }
-keep interface com.google.android.finsky.externalreferrer.** { *; }

-repackageclasses x
-allowaccessmodification

-renamesourcefileattribute SourceFile
-keepattributes RuntimeVisibleAnnotations,RuntimeInvisibleAnnotations

# Optional Flutter deferred-component API is not used by this application.
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
