# Sistem Penyewaan PS Games — Kelompok XX (SBD & PBO)

Aplikasi CLI Python + PostgreSQL untuk rental game konsol.

## Menjalankan
1. `pip install -r requirements.txt`
2. Buat database lalu jalankan berurutan:
   `sql/kelompok_XX_database.sql`, `sql/kelompok_XX_<NIM>.sql` (ketiga anggota), `sql/kelompok_XX_query.sql`
3. Atur koneksi bila perlu:
   `export RENTAL_DSN="dbname=postgres user=postgres host=localhost options='-c search_path=kelompok_xx'"`
4. `python main.py`

## Unit test
`pytest -v` — uji integrasi otomatis dilewati bila database tidak tersedia.

## Struktur
- `rental_ps/models.py` — entity (Pelanggan, Konsol, Game, UnitGame, Penyewaan, ItemSewa)
- `rental_ps/denda.py` — Strategy kebijakan denda
- `rental_ps/repositories.py` — Repository + Template Method (CRUD)
- `rental_ps/db.py` — Singleton koneksi + transaksi ACID
- `rental_ps/services.py` — proses sewa, pengembalian, laporan (memanggil PL/pgSQL)
