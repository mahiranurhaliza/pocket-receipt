# Aturan spesifik yang disarankan R8 / Android Gradle Plugin dari missing_rules.txt
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions$Builder
-dontwarn com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions

# Pertahankan supresi paket skrip bahasa ML Kit yang tidak digunakan
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Jaga kelas ML Kit dan Google Play Services agar tidak terhapus saat R8 minify/shrink
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.** { *; }
-keep interface com.google.mlkit.** { *; }
-keep interface com.google.android.gms.** { *; }

# Jaga atribut/anotasi dan enumerasi yang dipakai oleh library native/reflection
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod