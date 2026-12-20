# Persona, User Story, dan Skenario Uji Pengguna — Geoportal Mitigasi Bencana Kabupaten Pacitan

Kelompok 4 · Infrastruktur Informasi Geospasial (Minggu 14-15)

## 1. Persona

| Elemen | Persona 1 | Persona 2 | Persona 3 |
|---|---|---|---|
| Nama & peran | Pak Hendra, staf BPBD Kabupaten Pacitan | Bu Sari, staf Dinas Kesehatan Kabupaten Pacitan | Dimas, analis GIS / mahasiswa geomatika |
| Kategori pengguna | Pengambil keputusan | Pengambil keputusan / analis | Analis dan pengembang aplikasi |
| Tujuan utama | Menyusun prioritas mitigasi dan evakuasi: mengetahui kecamatan dan permukiman yang paling rawan | Memastikan fasilitas kesehatan tetap bisa diakses saat bencana dan menyiapkan rujukan cadangan | Memakai data bahaya Pacitan untuk analisis lanjutan tanpa mengunduh dan menyiapkan data dari nol |
| Kemampuan GIS (rendah/sedang/tinggi) | Rendah (terbiasa Excel dan peta cetak) | Rendah sampai sedang | Tinggi |
| Perangkat yang dipakai | Laptop kantor | Laptop kantor dan ponsel | Laptop dengan QGIS |
| Kebutuhan data | Indeks bahaya per jenis bencana, peringkat kecamatan, permukiman di zona bahaya tinggi | Lokasi faskes, faskes di zona bahaya tinggi, permukiman di sekitar faskes | Layer bahaya (raster dan vektor), batas kecamatan, metadata dan lisensi |
| Cara mengakses (portal web / WMS-WFS / unduh) | Portal web dan unduh CSV | Portal web dan unduh CSV | WMS/WFS/WCS di QGIS dan unduh GeoJSON |

## 2. User story

| ID | User story | Kriteria penerimaan (dapat diuji) | Komponen geoportal | Query/layanan terkait | Prioritas (W/S/C) |
|---|---|---|---|---|---|
| US-01 | Sebagai staf BPBD, saya ingin melihat kecamatan dengan indeks bahaya tertinggi, agar dapat menentukan wilayah prioritas mitigasi | Peringkat kecamatan dan grafik tampil di halaman Ringkasan; jenis bahaya dapat dipilih | Ringkasan | `fn_ringkasan_kecamatan` / tabel `analisis_multibencana` | W |
| US-02 | Sebagai staf BPBD, saya ingin mengetahui luas permukiman yang berada di zona bahaya tinggi, agar dapat memprioritaskan sosialisasi evakuasi | Luas permukiman terpapar tampil untuk jenis bahaya dan ambang yang dipilih (bawaan 0,7); hasil dapat diunduh CSV/GeoJSON | Peta + analisis (tab Paparan) + unduh | `fn_keterpaparan_permukiman`, `fn_zona_terpapar` / ST_Intersects | W |
| US-03 | Sebagai staf Dinas Kesehatan, saya ingin melihat faskes yang berada di zona bahaya tinggi, agar dapat menyiapkan faskes rujukan cadangan | Daftar dan titik faskes terpapar tampil di peta dengan nama dan kecamatan; dapat diunduh | Peta + analisis (tab Faskes) + unduh | `fn_faskes_terpapar` / ST_Intersects | W |
| US-04 | Sebagai staf Dinas Kesehatan, saya ingin mencari permukiman dalam radius tertentu dari sebuah faskes, agar dapat mengetahui wilayah yang terlayani | Radius dapat diatur 500 m sampai 5 km; area permukiman dalam radius tampil di peta | Peta + analisis (tab Radius) | `fn_permukiman_dalam_radius` / ST_DWithin | S |
| US-05 | Sebagai analis GIS di dinas lain, saya ingin memuat layer bahaya dan batas kecamatan ke QGIS, agar dapat menggabungkannya dengan data saya | Layer terbuka via WMS/WFS/WCS di QGIS tanpa unduh manual; alamat layanan tersedia di halaman Layanan OGC | Layanan OGC | GeoServer WMS/WFS/WCS | W |
| US-06 | Sebagai peneliti atau analis, saya ingin mengetahui sumber, tahun, dan lisensi setiap dataset, agar yakin data boleh dipakai dalam laporan | Katalog Data menampilkan produsen, tahun, CRS, dan lisensi tiap dataset | Katalog metadata | tabel `dataset_metadata` | W |

W = wajib, S = sebaiknya, C = jika sempat

## 3. Skenario uji pengguna (3 orang di luar kelompok)

Penguji tidak dibantu selama mengerjakan tugas. Waktu dicatat oleh penguji sendiri (laporan mandiri, sehingga kurang presisi). Format sel: berhasil? / waktu dalam detik.

| Tugas | Penguji 1 (berhasil? waktu) | Penguji 2 | Penguji 3 | Masalah yang ditemukan |
|---|---|---|---|---|
| T1. Temukan kecamatan dengan indeks multibahaya tertinggi di Kabupaten Pacitan (asal: US-01) | ya / 7 | ya / 10 | ya / 10 | Tidak ada masalah yang dilaporkan |
| T2. Cari permukiman dalam radius 1 km dari satu fasilitas kesehatan pilihan Anda (asal: US-04) | ya / 10 | ya / 10 | ya / 8 | Tidak ada masalah yang dilaporkan |
| T3. Temukan fasilitas kesehatan yang berada di zona bahaya banjir tinggi (ambang 0,7), lalu unduh daftarnya sebagai GeoJSON (asal: US-03) | ya / 20 | ya / 25 | ya / 27 | Langkah terbanyak (filter, ambang, unduh); termasuk tugas terlama (median 25 detik) |
| T4. Temukan lisensi dan tahun dataset Permukiman (asal: US-06) | ya / 8 | ya / 8 | ya / 10 | Tidak ada masalah yang dilaporkan |
| T5. Salin alamat WMS geoportal dan buka layer batas kecamatan di QGIS (asal: US-05) | ya / 30 | ya / 25 | ya / 30 | Tugas terlama (median 30 detik) karena melibatkan salin URL dan QGIS di luar aplikasi |

Ringkasan: keberhasilan tugas 15 dari 15 (100%). Median waktu: T1 10 detik, T2 10 detik, T3 25 detik, T4 8 detik, T5 30 detik.

Skor kepuasan (System Usability Scale, 0-100) dan komentar penguji:

| Penguji | Skor SUS | Komentar |
|---|---|---|
| Penguji 1 | 92,5 | Tidak ada komentar |
| Penguji 2 | 90,0 | Cara menghapus atau reset setelah selesai set analisis belum ada; responsivitas web masih kurang dan tampilan (UI) masih terpotong |
| Penguji 3 | 97,5 | Tidak ada |
| **Rata-rata** | **93,3 (sangat baik)** | Acuan: 68 = rata-rata, 80,3 atau lebih = sangat baik |

### Temuan dan rencana perbaikan

| No | Temuan (sumber) | Rencana perbaikan | Status |
|---|---|---|---|
| 1 | Belum ada cara menghapus atau me-reset hasil analisis (penguji 2) | Tambahkan tombol untuk membersihkan hasil analisis di peta | Rencana |
| 2 | Responsivitas kurang dan UI terpotong pada tampilan tertentu (penguji 2) | Periksa dan perbaiki tata letak pada layar yang lebih kecil | Rencana |

### Keterbatasan uji

- Hanya 3 penguji, sehingga hasilnya indikatif, bukan representatif.
- Skor yang seragam tinggi dapat dipengaruhi bias penguji yang mengenal kelompok.
- Waktu dicatat sendiri oleh penguji, bukan diamati langsung oleh kelompok.

## 4. Diagram proses bisnis

```
Sumber data  -->  Validasi  -->  PostGIS  -->  Aplikasi Shiny  ----\
(BIG, BNPB)      (audit,        (impor,       GeoServer         --->  Pengguna  -->  Umpan balik  -->  Pemutakhiran
                  QA)            index)       (WMS/WFS/WCS)     ----/               / koreksi            (kembali ke Sumber data)
```

| Langkah | Pelaku | Alat | Frekuensi |
|---|---|---|---|
| Menyediakan data baru | Produsen data (BIG untuk batas, permukiman, faskes; BNPB/InaRISK untuk indeks bahaya) | Portal unduh produsen | Saat ada rilis baru (perkiraan tahunan) |
| Validasi dan audit kualitas | Pengelola portal (Kelompok 5) | `audit_data_pacitan.R`, QA basis data | Setiap ada data baru |
| Impor ke PostGIS dan pembuatan index | Pengelola portal | ogr2ogr / raster2pgsql, psql | Setiap ada data baru |
| Pembaruan metadata dan layanan | Pengelola portal | Tabel `dataset_metadata`, GeoServer | Setiap ada data baru |
| Persetujuan terbit | Wali data / penanggung jawab (untuk tugas ini: dosen pengampu atau asisten) | Pemeriksaan hasil QA dan demo | Sebelum data diterbitkan |
| Penggunaan | Pengguna (BPBD, Dinas Kesehatan, analis GIS) | Portal web, QGIS | Berkelanjutan |
| Umpan balik dan koreksi | Pengguna menyampaikan, pengelola portal menindaklanjuti | Catatan masalah / repositori | Berkelanjutan, ditinjau berkala |
