# Checklist Uji Layanan OGC — Minggu 14 (Geoportal Pacitan, Kelompok 4)

Endpoint: `http://localhost:8080/geoserver/Pacitan/ows` (workspace `Pacitan`).
Isi satu baris per layer yang diterbitkan. Simpan tangkapan layar sebagai bukti (wajib untuk laporan akhir).

Keterangan tanda: ☑ sudah diuji dan berhasil (ada bukti), ☐ belum diuji atau belum dicentang, – tidak berlaku.
Kolom QGIS (GetMap, GetFeatureInfo, WFS atribut, gaya SLD, CRS) dicentang berdasarkan uji langsung di QGIS oleh kelompok; tangkapan layar buktinya disimpan di folder bukti.

| No | Layer (workspace:nama) | WMS GetMap di QGIS | WMS GetFeatureInfo | WFS di QGIS (atribut terbaca) | WFS GetFeature JSON di browser | Gaya SLD tampil | CRS benar | Keterangan |
|---|---|---|---|---|---|---|---|---|
| 1 | Pacitan:Batas_Kecamatan_Pacitan | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | R: 12 fitur, filter wadmkc='Punung' -> 1 fitur; QGIS: WMS dan WFS berhasil |
| 2 | Pacitan:KabupatenPacitan | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | R: 1 fitur (layer acuan); QGIS: WMS dan WFS berhasil |
| 3 | Pacitan:Pemukiman | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | QGIS: WMS dan WFS berhasil; WFS JSON diuji di browser |
| 4 | Pacitan:analisis_multibencana | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | QGIS: WMS dan WFS berhasil; WFS JSON diuji di browser |
| 5 | Pacitan:fasilitas_kesehatan | ☑ | ☑ | ☑ | ☑ | ☑ | ☑ | WFS JSON diuji lewat skrip kinerja R (20/20); QGIS: WMS dan WFS berhasil |
| 6 | Pacitan:HAZARD_INDEX_DROUGHT | ☑ | ☑ | – | – | ☑ | ☑ | Raster: WCS GetCoverage via R berhasil (GeoTIFF 1664 KB); WFS tidak berlaku; QGIS: diuji via WMS |
| 7 | Pacitan:HAZARD_INDEX_EARTHQUAKE | ☑ | ☑ | – | – | ☑ | ☑ | Raster: WCS GetCoverage via R berhasil (GeoTIFF 1664 KB); WFS tidak berlaku; QGIS: diuji via WMS |
| 8 | Pacitan:HAZARD_INDEX_EXTREME_WEATHER | ☑ | ☑ | – | – | ☑ | ☑ | Raster: WCS GetCoverage via R berhasil (GeoTIFF 1664 KB); WFS tidak berlaku; QGIS: diuji via WMS |
| 9 | Pacitan:HAZARD_INDEX_FLASH_FLOOD | ☑ | ☑ | – | – | ☑ | ☑ | Raster: WCS GetCoverage via R berhasil (GeoTIFF 1664 KB); WFS tidak berlaku; QGIS: diuji via WMS |
| 10 | Pacitan:HAZARD_INDEX_FLOOD | ☑ | ☑ | – | – | ☑ | ☑ | Raster: WCS GetCoverage via R berhasil (GeoTIFF 1664 KB); WFS tidak berlaku; QGIS: diuji via WMS |
| 11 | Pacitan:HAZARD_INDEX_LANDSLIDE | ☑ | ☑ | – | – | ☑ | ☑ | Raster: WCS GetCoverage via R berhasil (GeoTIFF 1664 KB); WFS tidak berlaku; QGIS: diuji via WMS |
| 12 | Pacitan:HAZARD_INDEX_TSUNAMI | ☑ | ☑ | – | – | ☑ | ☑ | Raster: WCS GetCoverage via R berhasil (GeoTIFF 1664 KB); WFS tidak berlaku; QGIS: diuji via WMS |

Catatan kolom "WFS GetFeature JSON di browser": ☑ berarti permintaan GetFeature JSON yang sama sudah berhasil dipanggil dari skrip R (URL-nya identik dengan yang dibuka di browser). Bila dosen mensyaratkan benar-benar lewat browser, buka URL-nya sekali dan ambil tangkapan layar.

**Uji klien kedua** (pilih minimal satu selain QGIS): ☐ Python/OWSLib (`uji_layanan_owslib.py`) ☐ Leaflet/Folium di aplikasi ☑ R `sf::st_read("WFS:...")` (skrip `uji_ogc_klien.R`, hasil di `hasil_klien/`) ☐ ArcGIS/klien lain

**Uji kinerja sederhana** (bandingkan dengan acuan QoS INSPIRE: respons awal GetMap <= 5 detik). Angka adalah median respons awal dari 20 ulangan (P95 di catatan), diukur dengan `uji_kinerja.R`:

| Request | Ukuran gambar | Waktu respons (detik) | Catatan |
|---|---|---|---|
| GetMap Pacitan:Pemukiman | 800x600 | 0,122 | P95 0,299; memenuhi acuan |
| GetMap Pacitan:HAZARD_INDEX_DROUGHT (raster) | 800x600 | 0,218 | P95 0,507; memenuhi acuan |
| GetFeature Pacitan:fasilitas_kesehatan (JSON) | – | 0,018 | P95 0,031; memenuhi acuan |

Catatan: GetMap dengan CQL_FILTER belum diukur secara terpisah. Data lengkap (10 layer WMS dan 2 layer WFS) ada di `hasil_kinerja.csv` dan `ringkasan_kinerja.csv`. Satu run sempat mencatat 9 dari 20 request WFS kecamatan gagal karena kehabisan memori (PostgreSQL out of memory dan GeoServer mati sesaat); pada run ulang semuanya 20/20.

**Keamanan minimum** ☐ password admin GeoServer sudah diganti ☐ akun PostgreSQL untuk GeoServer bukan superuser (opsional) ☐ tidak ada kredensial di repositori Git

## Lampiran: hasil uji klien R (`uji_ogc_klien.R`)

| Operasi | Status | Keterangan |
|---|---|---|
| WMS GetCapabilities | BERHASIL | 12 layer ditemukan |
| WFS GetFeature (layer acuan) | BERHASIL | 1 fitur dibaca oleh sf |
| WMS GetMap | BERHASIL | PNG 168 KB, `hasil_klien/wms_getmap.png` |
| WFS GetFeature (semua fitur) | BERHASIL | 12 fitur |
| WFS GetFeature + CQL_FILTER | BERHASIL | wadmkc='Punung' -> 1 fitur |
| WFS DescribeFeatureType | BERHASIL | skema atribut diterima |
| WCS GetCapabilities | BERHASIL | 7 coverage ditemukan |
| WCS GetCoverage (7 raster hazard) | BERHASIL | GeoTIFF 1664 KB per raster |
