# MainActivity is part of the exported JNI symbol, and NativeBridgeValues is
# resolved by its exact binary name from C++. Everything else remains eligible
# for R8 shrinking, optimization, renaming and package repacking.
-keepnames class com.bookingger.scrabeus.chillyy.MainActivity
-keepclassmembers class com.bookingger.scrabeus.chillyy.MainActivity {
    native <methods>;
}
-keep,allowoptimization class com.bookingger.scrabeus.chillyy.NativeBridgeValues {
    public static <methods>;
}

-repackageclasses x
-allowaccessmodification
-adaptclassstrings

-renamesourcefileattribute SourceFile
-keepattributes RuntimeVisibleAnnotations,RuntimeInvisibleAnnotations

# Optional Flutter deferred-component API is not used by this application.
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
