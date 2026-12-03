# rental_game_playstore
# Sistem Manajemen Penyewaan Game PlayStation

## Anggota Kelompok

| Nama | NIM |
|---|---|
| Amanda Putri Riyanti | 01082250037 |
| Kiran Syariah Rambi | 01082250036 |
| Stevany Siregar | 01082250035 |

## Mata Kuliah

Sistem Basis Data dan Pemrograman Berorientasi Objek

---

## Deskripsi Proyek

Proyek ini merupakan perancangan sistem informasi untuk mengelola usaha penyewaan game PlayStation berbasis konsol PS4 dan PS5. Sistem dirancang untuk membantu proses pengelolaan pelanggan, katalog game, unit fisik game, transaksi penyewaan, pengembalian, hingga perhitungan denda secara terstruktur.

Sistem menggunakan PostgreSQL sebagai basis data dan menerapkan konsep Object-Oriented Programming (OOP) dengan antarmuka berbasis Command-Line Interface (CLI).

Proyek ini berfokus pada penerapan konsep perancangan basis data, normalisasi, SQL, serta mekanisme transaksi untuk menjaga konsistensi dan integritas data.

## Tujuan Proyek

- Mengelola data pelanggan dan katalog game PlayStation.
- Mencatat transaksi penyewaan yang dapat mencakup beberapa unit game.
- Memvalidasi ketersediaan dan kondisi fisik unit game.
- Menghitung biaya penyewaan dan denda keterlambatan secara otomatis.
- Mengelola proses pengembalian game.
- Menyediakan laporan pendapatan berdasarkan bulan pengembalian.
- Menjaga konsistensi data menggunakan constraint, trigger, stored procedure, dan transaksi ACID.

## Teknologi yang Digunakan

| Teknologi | Kegunaan |
|---|---|
| PostgreSQL | Sistem manajemen basis data |
| SQL | Pengelolaan dan manipulasi data |
| PL/pgSQL | Pembuatan trigger dan stored procedure |
| Python | Bahasa pemrograman aplikasi |
| OOP | Pendekatan pemrograman berorientasi objek |
| Command-Line Interface | Antarmuka pengguna |
| Unit Testing | Pengujian fungsi sistem |

## Fitur Utama

### 1. Manajemen Pelanggan
- Mendaftarkan pelanggan baru.
- Menyimpan nama, nomor telepon, alamat, dan tanggal pendaftaran.
- Memastikan nomor telepon bersifat unik.
- Memvalidasi nomor telepon dengan panjang 9–15 digit.

### 2. Manajemen Katalog Game
- Mengelola data konsol PS4 dan PS5.
- Menambahkan judul game beserta genre dan rating usia.
- Mengelola unit fisik berupa kaset atau disc.
- Memberikan kode unik untuk setiap unit game.
- Memantau kondisi dan status ketersediaan unit.

### 3. Transaksi Penyewaan
- Mencatat penyewaan berdasarkan pelanggan terdaftar.
- Mendukung penyewaan lebih dari satu unit dalam satu transaksi.
- Memvalidasi kondisi dan ketersediaan unit.
- Menghitung biaya berdasarkan tarif harian dan lama sewa.
- Menyimpan tarif pada saat transaksi dilakukan.

### 4. Pengembalian dan Denda
- Memproses pengembalian seluruh unit dalam satu transaksi.
- Menghitung denda keterlambatan secara otomatis.
- Mengubah status unit menjadi tersedia setelah dikembalikan.
- Mencatat total biaya dan denda setiap transaksi.

### 5. Laporan Pendapatan
- Menampilkan pendapatan penyewaan.
- Menghitung pendapatan denda.
- Mengelompokkan pendapatan berdasarkan bulan pengembalian.
- Menampilkan subtotal tahunan dan total keseluruhan.

## Aturan Tarif Penyewaan

| Jenis Konsol | Tarif per Hari |
|---|---:|
| PlayStation 5 | Rp50.000 |
| PlayStation 4 | Rp30.000 |

Ketentuan penyewaan:
- Lama penyewaan minimal 1 hari dan maksimal 14 hari.
- Satu transaksi dilakukan oleh satu pelanggan.
- Satu transaksi dapat berisi beberapa unit game.
- Unit yang rusak atau sedang disewa tidak dapat disewakan kembali.
- Pengembalian tepat waktu tidak dikenakan denda.
- Denda keterlambatan dihitung berdasarkan tarif harian, faktor denda, dan jumlah hari keterlambatan.

## Perancangan Basis Data

Basis data dirancang menggunakan pendekatan Entity Relationship Diagram (ERD) dengan notasi Chen dan dinormalisasi hingga Third Normal Form (3NF).

Sistem memiliki tujuh tabel utama:

| Tabel | Fungsi |
|---|---|
| `pelanggan` | Menyimpan informasi pelanggan |
| `konsol` | Menyimpan jenis konsol dan tarif |
| `game` | Menyimpan katalog game |
| `unit_game` | Menyimpan unit fisik game |
| `penyewaan` | Menyimpan data transaksi penyewaan |
| `detail_penyewaan` | Menyimpan rincian unit dalam transaksi |
| `pengaturan` | Menyimpan parameter sistem |

## Implementasi Database

### 1. Database Constraints
- PRIMARY KEY
- FOREIGN KEY
- UNIQUE
- NOT NULL
- CHECK
- DEFAULT

### 2. Indexing

Index diterapkan pada beberapa foreign key untuk membantu mempercepat proses JOIN dan pengambilan data.

### 3. Trigger

Terdapat dua trigger utama:
- Validasi penyewaan: memeriksa batas maksimal lama sewa dan mengisi tanggal jatuh tempo secara otomatis.
- Validasi unit sewa: memastikan unit tidak rusak atau sedang disewa sebelum transaksi dicatat.

### 4. Stored Procedure

Terdapat dua stored procedure utama:
- `pr_buat_penyewaan`: memproses transaksi penyewaan beserta detail unit dan perhitungan biaya.
- `pr_proses_pengembalian`: memproses pengembalian, menghitung denda, dan memperbarui status unit.

## Query SQL

Proyek ini mengimplementasikan enam query kompleks untuk memenuhi kebutuhan informasi sistem:

| No. | Query | Konsep SQL |
|---|---|---|
| 1 | Daftar Unit yang Tersedia | INNER JOIN |
| 2 | Daftar Pelanggan Setia | JOIN, COUNT, SUM, GROUP BY, HAVING |
| 3 | Daftar Game yang Kurang Diminati | Subquery, NOT EXISTS |
| 4 | Transaksi di Atas Rata-Rata | Subquery, AVG |
| 5 | Laporan Pendapatan Bulanan | Agregasi, GROUP BY ROLLUP |
| 6 | Pelanggan yang Belum Pernah Menyewa | EXCEPT |

## Penerapan Transaksi ACID

Sistem menerapkan prinsip ACID untuk menjaga keandalan transaksi basis data.

- **Atomicity:** Seluruh proses penyewaan berhasil atau dibatalkan secara keseluruhan.
- **Consistency:** Data harus selalu memenuhi aturan bisnis dan constraint yang ditentukan.
- **Isolation:** Transaksi yang berjalan bersamaan tidak boleh menyebabkan satu unit disewakan kepada dua pelanggan.
- **Durability:** Data yang telah berhasil di-COMMIT akan tersimpan secara permanen.
