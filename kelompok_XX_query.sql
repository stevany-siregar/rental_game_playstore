/* =====================================================================
   kelompok_XX_query.sql
   Kumpulan query kompleks (JOIN, subquery, agregasi, set operation,
   ROLLUP/CUBE, view) - Kelompok XX
   Prasyarat : kelompok_XX_database.sql sudah dijalankan
   ===================================================================== */
SET search_path TO kelompok_xx;

-- Q1 (INNER JOIN 3 tabel + WHERE)
-- Katalog unit yang siap disewa saat ini beserta tarifnya
SELECT k.nama AS konsol, g.judul, g.rating_usia, u.kode_unit, k.tarif_per_hari
FROM unit_game AS u
INNER JOIN game AS g   ON u.id_game = g.id_game
INNER JOIN konsol AS k ON g.id_konsol = k.id_konsol
WHERE u.status = 'tersedia'
  AND u.kondisi = 'baik'
ORDER BY k.nama, g.judul, u.kode_unit;

-- Q2 (JOIN + GROUP BY + HAVING)
-- Pelanggan yang sudah menyewa minimal 2 kali beserta total pembayarannya
SELECT p.nama, p.no_hp,
       COUNT(s.id_sewa) AS jumlah_transaksi,
       SUM(s.total_biaya + s.total_denda) AS total_bayar
FROM pelanggan AS p
INNER JOIN penyewaan AS s ON p.id_pelanggan = s.id_pelanggan
GROUP BY p.id_pelanggan, p.nama, p.no_hp
HAVING COUNT(s.id_sewa) >= 2
ORDER BY total_bayar DESC;

-- Q3 (subquery terkorelasi + NOT EXISTS)
-- Game yang tidak disewa sama sekali dalam 30 hari terakhir
-- (per 3 Desember 2026), kandidat game yang perlu dipromosikan
SELECT g.judul, k.nama AS konsol
FROM game AS g
INNER JOIN konsol AS k ON g.id_konsol = k.id_konsol
WHERE NOT EXISTS (
    SELECT 1
    FROM unit_game AS u
    INNER JOIN detail_penyewaan AS d ON u.id_unit = d.id_unit
    INNER JOIN penyewaan AS s        ON d.id_sewa = s.id_sewa
    WHERE u.id_game = g.id_game
      AND s.tgl_sewa >= DATE '2026-12-03' - 30
)
ORDER BY g.judul;

-- Q4 (subquery skalar)
-- Transaksi yang total biayanya di atas rata-rata seluruh transaksi
SELECT s.id_sewa, p.nama, s.tgl_sewa, s.total_biaya
FROM penyewaan AS s
INNER JOIN pelanggan AS p ON s.id_pelanggan = p.id_pelanggan
WHERE s.total_biaya > (SELECT AVG(total_biaya) FROM penyewaan)
ORDER BY s.total_biaya DESC;

-- Q5 (ROLLUP)
-- Pendapatan per tahun dan bulan pengembalian, dengan subtotal per tahun
-- dan total keseluruhan. Hanya transaksi yang sudah dikembalikan.
SELECT EXTRACT(YEAR FROM tgl_kembali)  AS tahun,
       EXTRACT(MONTH FROM tgl_kembali) AS bulan,
       COUNT(*)                        AS jumlah_transaksi,
       SUM(total_biaya)                AS pendapatan_sewa,
       SUM(total_denda)                AS pendapatan_denda,
       SUM(total_biaya + total_denda)  AS total_pendapatan
FROM penyewaan
WHERE tgl_kembali IS NOT NULL
GROUP BY ROLLUP (EXTRACT(YEAR FROM tgl_kembali), EXTRACT(MONTH FROM tgl_kembali))
ORDER BY tahun NULLS LAST, bulan NULLS LAST;

-- Q6 (CUBE)
-- Jumlah unit per konsol dan per kondisi, lengkap dengan subtotal
-- per konsol, subtotal per kondisi, dan total keseluruhan
SELECT k.nama AS konsol, u.kondisi, COUNT(*) AS jumlah_unit
FROM unit_game AS u
INNER JOIN game AS g   ON u.id_game = g.id_game
INNER JOIN konsol AS k ON g.id_konsol = k.id_konsol
GROUP BY CUBE (k.nama, u.kondisi)
ORDER BY k.nama NULLS LAST, u.kondisi NULLS LAST;

-- Q7 (set operation EXCEPT)
-- Pelanggan terdaftar yang belum pernah menyewa sama sekali
SELECT id_pelanggan, nama FROM pelanggan
EXCEPT
SELECT p.id_pelanggan, p.nama
FROM pelanggan AS p
INNER JOIN penyewaan AS s ON p.id_pelanggan = s.id_pelanggan
ORDER BY nama;

-- Q8 (derived table / subquery pada FROM)
-- Genre yang jumlah penyewaannya di atas rata-rata seluruh genre
SELECT t.genre, t.kali_disewa
FROM (
    SELECT g.genre, COUNT(*) AS kali_disewa
    FROM detail_penyewaan AS d
    INNER JOIN unit_game AS u ON d.id_unit = u.id_unit
    INNER JOIN game AS g      ON u.id_game = g.id_game
    GROUP BY g.genre
) AS t
WHERE t.kali_disewa > (
    SELECT AVG(x.jumlah)
    FROM (
        SELECT COUNT(*) AS jumlah
        FROM detail_penyewaan AS d
        INNER JOIN unit_game AS u ON d.id_unit = u.id_unit
        INNER JOIN game AS g      ON u.id_game = g.id_game
        GROUP BY g.genre
    ) AS x
)
ORDER BY t.kali_disewa DESC;

-- ---------------------------------------------------------------------
-- VIEW
-- ---------------------------------------------------------------------

-- View transaksi terlambat: sudah lewat jatuh tempo, belum dikembalikan
CREATE OR REPLACE VIEW v_transaksi_terlambat AS
SELECT s.id_sewa, p.nama, p.no_hp, s.tgl_sewa, s.tgl_jatuh_tempo,
       CURRENT_DATE - s.tgl_jatuh_tempo AS hari_terlambat
FROM penyewaan AS s
INNER JOIN pelanggan AS p ON s.id_pelanggan = p.id_pelanggan
WHERE s.tgl_kembali IS NULL
  AND s.tgl_jatuh_tempo < CURRENT_DATE;

SELECT * FROM v_transaksi_terlambat ORDER BY hari_terlambat DESC;

-- Materialized view pendapatan bulanan (laporan berat, tidak harus real-time)
DROP MATERIALIZED VIEW IF EXISTS mv_pendapatan_bulanan;
CREATE MATERIALIZED VIEW mv_pendapatan_bulanan AS
SELECT EXTRACT(YEAR FROM tgl_kembali)  AS tahun,
       EXTRACT(MONTH FROM tgl_kembali) AS bulan,
       SUM(total_biaya + total_denda)  AS total_pendapatan
FROM penyewaan
WHERE tgl_kembali IS NOT NULL
GROUP BY EXTRACT(YEAR FROM tgl_kembali), EXTRACT(MONTH FROM tgl_kembali);

REFRESH MATERIALIZED VIEW mv_pendapatan_bulanan;
SELECT * FROM mv_pendapatan_bulanan ORDER BY tahun, bulan;
