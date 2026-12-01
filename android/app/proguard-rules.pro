# Flutter Wrapper
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Nearby Connections
-keep class com.google.android.gms.nearby.** { *; }
-keep class com.google.android.gms.common.** { *; }

# Mantain everything for nearby_connections
-keep class com.alann.nearby_connections.** { *; }

# Marshaling/Unmarshaling for JSON
-keepclassmembers class * {
  @com.google.gson.annotations.SerializedName <fields>;
}

# Google Play Core (Fix for R8 Missing Classes)
-dontwarn com.google.android.play.core.**
-dontwarn com.google.android.gms.nearby.**
