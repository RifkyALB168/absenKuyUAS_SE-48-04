# absenKuy Mobile

Aplikasi Flutter (Android). Petunjuk menjalankan dan penjelasan arsitektur ada di [README utama](../README.md).

## Peta OpenStreetMap

Peta memakai `flutter_map` dengan tile OpenStreetMap. Tidak perlu kunci API dan tidak ada konfigurasi `MAPS_API_KEY` yang harus disiapkan sebelum build. Sumber tile adalah `https://tile.openstreetmap.org/{z}/{x}/{y}.png`, dan atribusi "© OpenStreetMap contributors" ditampilkan pada peta melalui `SimpleAttributionLayer`.

Tile publik OpenStreetMap hanya untuk pilot dan uji lokal. Jangan gunakan untuk beban produksi; bila pengguna bertambah banyak, sediakan server tile sendiri atau penyedia tile berbayar.
