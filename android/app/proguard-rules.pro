# Keep Flutter engine & embedding wrappers (without Play Core deferred-component stubs)
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn com.google.android.play.core.**

# MainActivity MethodChannels & Boot/Notification entrypoints
-keep class com.tempshot.tempshot.** { *; }

# flutter_local_notifications + Gson serialization (prevents release-only crash on zonedSchedule)
-keep class com.dexterous.** { *; }
-keep class com.google.gson.** { *; }
-keepattributes Signature,InnerClasses,*Annotation*
-keep class sun.misc.Unsafe { *; }
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer

# WorkManager (background periodic scan)
-keep class dev.fluttercommunity.workmanager.** { *; }
-keep class androidx.work.** { *; }
-keep class * extends androidx.work.Worker
-keep class * extends androidx.work.ListenableWorker

# ONNX Runtime JNI callbacks & native bindings
-keep class ai.onnxruntime.** { *; }
-keepclasseswithmembernames class * {
    native <methods>;
}

# PhotoManager & SQLite3 native libraries
-keep class com.fluttercandies.photo_manager.** { *; }
-keep class eu.simonbinder.sqlite3_flutter_libs.** { *; }
-keep class org.sqlite.** { *; }

# Google ML Kit Latin text recognition + GMS common
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
-dontwarn org.slf4j.**
-dontwarn javax.annotation.**
