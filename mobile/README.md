# absenKuy Mobile

Aplikasi Flutter (Android). Petunjuk menjalankan dan penjelasan arsitektur ada di [README utama](../README.md).

## Peta Google Maps

Peta memakai `google_maps_flutter`. Siapkan kunci Google Maps API (billing-enabled Google Cloud) sebelum build:

1. Tambahkan `MAPS_API_KEY=<kunci>` ke `mobile/android/local.properties` (gitignored), atau set variabel environment `MAPS_API_KEY`.
2. `mobile/android/app/build.gradle.kts` membaca nilai itu dan mengisi `manifestPlaceholders["MAPS_API_KEY"]` untuk meta-data `com.google.android.geo.API_KEY`.

Jangan pernah commit kunci ke file yang dilacak Git.
