/* =====================================================================
   kelompok_XX_<NIM_ANGGOTA_2>.sql
   Studi Kasus 4.2 : Penagihan keterlambatan dan proses pengembalian
                     unit untuk petugas pengembalian
   Pembuat         : [Nama Anggota 2]
   Prasyarat       : kelompok_XX_database.sql sudah dijalankan
   ===================================================================== */
SET search_path TO kelompok_xx;

/* fn_daftar_keterlambatan
   Tujuan    : menyusun daftar transaksi yang belum dikembalikan dan sudah
               lewat jatuh tempo pada tanggal cek, lengkap dengan kontak
               pelanggan, unit yang dibawa, dan estimasi denda berjalan
   Parameter : p_tgl_cek       date     tanggal acuan pengecekan
               p_faktor_denda  numeric  faktor denda (NULL = pakai
                                        nilai tabel pengaturan)
   Kembalian : tabel id_sewa, nama, no_hp, unit_dibawa, jumlah_unit,
               tgl_jatuh_tempo, hari_telat, estimasi_denda
   Pembuat   : [Nama Anggota 2] */
CREATE OR REPLACE FUNCTION fn_daftar_keterlambatan(
    p_tgl_cek date, p_faktor_denda numeric DEFAULT NULL)
RETURNS TABLE (id_sewa int, nama varchar, no_hp varchar, unit_dibawa text,
               jumlah_unit bigint, tgl_jatuh_tempo date, hari_telat int,
               estimasi_denda numeric)
AS $$
DECLARE
    r_sewa      record;
    r_unit      record;
    v_daftar    text;
    v_jumlah    bigint;
    v_tarif_sum numeric;
    v_faktor    numeric;
BEGIN
    -- faktor denda: parameter atau nilai pada tabel pengaturan
    IF p_faktor_denda IS NULL THEN
        SELECT faktor_denda INTO v_faktor FROM pengaturan WHERE id_pengaturan = 1;
    ELSE
        v_faktor := p_faktor_denda;
    END IF;

    IF p_tgl_cek IS NULL THEN
        RAISE EXCEPTION 'Tanggal cek wajib diisi';
    END IF;
    IF v_faktor <= 0 THEN
        RAISE EXCEPTION 'Faktor denda % tidak valid (harus > 0)', v_faktor;
    END IF;

    -- setiap transaksi yang terlambat
    FOR r_sewa IN
        SELECT s.id_sewa, p.nama, p.no_hp, s.tgl_jatuh_tempo
        FROM penyewaan AS s
        INNER JOIN pelanggan AS p ON s.id_pelanggan = p.id_pelanggan
        WHERE s.tgl_kembali IS NULL
          AND s.tgl_jatuh_tempo < p_tgl_cek
        ORDER BY s.tgl_jatuh_tempo
    LOOP
        v_daftar := '';
        v_jumlah := 0;
        v_tarif_sum := 0;

        -- kumpulkan unit yang dibawa pelanggan pada transaksi ini
        FOR r_unit IN
            SELECT u.kode_unit, g.judul, d.tarif_harian
            FROM detail_penyewaan AS d
            INNER JOIN unit_game AS u ON d.id_unit = u.id_unit
            INNER JOIN game AS g      ON u.id_game = g.id_game
            WHERE d.id_sewa = r_sewa.id_sewa
            ORDER BY u.kode_unit
        LOOP
            IF v_jumlah > 0 THEN
                v_daftar := v_daftar || ', ';
            END IF;
            v_daftar    := v_daftar || r_unit.judul || ' [' || r_unit.kode_unit || ']';
            v_jumlah    := v_jumlah + 1;
            v_tarif_sum := v_tarif_sum + r_unit.tarif_harian;
        END LOOP;

        id_sewa         := r_sewa.id_sewa;
        nama            := r_sewa.nama;
        no_hp           := r_sewa.no_hp;
        unit_dibawa     := v_daftar;
        jumlah_unit     := v_jumlah;
        tgl_jatuh_tempo := r_sewa.tgl_jatuh_tempo;
        hari_telat      := p_tgl_cek - r_sewa.tgl_jatuh_tempo;
        estimasi_denda  := ROUND(v_faktor * v_tarif_sum * hari_telat, 2);
        RETURN NEXT;
    END LOOP;

    IF NOT FOUND THEN
        RAISE NOTICE 'Tidak ada transaksi terlambat per %', p_tgl_cek;
    END IF;
END;
$$ LANGUAGE plpgsql;


/* pr_proses_pengembalian
   Tujuan    : memproses pengembalian SEMUA unit dalam satu transaksi
               sekaligus: hitung denda per unit (faktor x tarif x hari
               telat) dan simpan pada detail, simpan tgl_kembali
               dan total_denda, kembalikan
               status unit menjadi 'tersedia', dan tandai unit yang rusak
   Parameter : p_id_sewa          int      transaksi yang dikembalikan
               p_tgl_kembali      date     tanggal pengembalian
               p_kode_unit_rusak  text[]   unit yang kembali rusak (opsional)
               p_faktor_denda     numeric  faktor denda (NULL = pakai
                                        nilai tabel pengaturan)
   Pembuat   : [Nama Anggota 2] */
CREATE OR REPLACE PROCEDURE pr_proses_pengembalian(
    p_id_sewa         int,
    p_tgl_kembali     date,
    p_kode_unit_rusak text[]  DEFAULT '{}',
    p_faktor_denda    numeric DEFAULT NULL)
LANGUAGE plpgsql AS $$
DECLARE
    v_id_pelanggan int;
    v_tgl_sewa     date;
    v_jatuh_tempo  date;
    v_tgl_kembali  date;
    v_total_biaya  numeric;
    v_nama         varchar;
    v_hari_telat   int;
    v_denda_unit   numeric;
    v_total_denda  numeric := 0;
    v_faktor       numeric;
    r              record;
BEGIN
    -- faktor denda: parameter atau nilai pada tabel pengaturan
    IF p_faktor_denda IS NULL THEN
        SELECT faktor_denda INTO v_faktor FROM pengaturan WHERE id_pengaturan = 1;
    ELSE
        v_faktor := p_faktor_denda;
    END IF;

    -- 1) validasi transaksi
    SELECT id_pelanggan, tgl_sewa, tgl_jatuh_tempo, tgl_kembali, total_biaya
    INTO v_id_pelanggan, v_tgl_sewa, v_jatuh_tempo, v_tgl_kembali, v_total_biaya
    FROM penyewaan
    WHERE id_sewa = p_id_sewa;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Transaksi #% tidak ditemukan', p_id_sewa;
    ELSIF v_tgl_kembali IS NOT NULL THEN
        RAISE EXCEPTION 'Transaksi #% sudah dikembalikan pada %', p_id_sewa, v_tgl_kembali;
    ELSIF p_tgl_kembali IS NULL OR p_tgl_kembali < v_tgl_sewa THEN
        RAISE EXCEPTION 'Tanggal kembali % tidak boleh sebelum tanggal sewa %',
            p_tgl_kembali, v_tgl_sewa;
    END IF;

    -- unit rusak yang dilaporkan harus bagian dari transaksi ini
    IF array_length(p_kode_unit_rusak, 1) IS NOT NULL THEN
        FOR i IN 1..array_length(p_kode_unit_rusak, 1) LOOP
            PERFORM 1
            FROM detail_penyewaan AS d
            INNER JOIN unit_game AS u ON d.id_unit = u.id_unit
            WHERE d.id_sewa = p_id_sewa
              AND u.kode_unit = p_kode_unit_rusak[i];

            IF NOT FOUND THEN
                RAISE EXCEPTION 'Unit % bukan bagian dari transaksi #%',
                    p_kode_unit_rusak[i], p_id_sewa;
            END IF;
        END LOOP;
    END IF;

    SELECT nama INTO v_nama FROM pelanggan WHERE id_pelanggan = v_id_pelanggan;

    -- 2) hitung hari terlambat (0 jika kembali pada/sebelum jatuh tempo)
    IF p_tgl_kembali > v_jatuh_tempo THEN
        v_hari_telat := p_tgl_kembali - v_jatuh_tempo;
    ELSE
        v_hari_telat := 0;
    END IF;

    -- 3) denda per unit + kembalikan status unit
    FOR r IN
        SELECT u.id_unit, u.kode_unit, g.judul, d.tarif_harian
        FROM detail_penyewaan AS d
        INNER JOIN unit_game AS u ON d.id_unit = u.id_unit
        INNER JOIN game AS g      ON u.id_game = g.id_game
        WHERE d.id_sewa = p_id_sewa
        ORDER BY u.kode_unit
    LOOP
        v_denda_unit  := ROUND(v_faktor * r.tarif_harian * v_hari_telat, 2);
        v_total_denda := v_total_denda + v_denda_unit;

        -- simpan denda per unit pada detail transaksi
        UPDATE detail_penyewaan SET denda = v_denda_unit
        WHERE id_sewa = p_id_sewa AND id_unit = r.id_unit;

        IF r.kode_unit = ANY (p_kode_unit_rusak) THEN
            UPDATE unit_game SET status = 'tersedia', kondisi = 'rusak'
            WHERE id_unit = r.id_unit;
        ELSE
            UPDATE unit_game SET status = 'tersedia'
            WHERE id_unit = r.id_unit;
        END IF;

        RAISE NOTICE '  % (%): denda Rp %', r.kode_unit, r.judul, v_denda_unit;
    END LOOP;

    -- 4) tutup transaksi
    UPDATE penyewaan
    SET tgl_kembali = p_tgl_kembali,
        total_denda = v_total_denda
    WHERE id_sewa = p_id_sewa;

    RAISE NOTICE 'Transaksi #% (%) dikembalikan %, telat % hari. Total denda Rp %, total bayar Rp %',
        p_id_sewa, v_nama, p_tgl_kembali, v_hari_telat, v_total_denda,
        v_total_biaya + v_total_denda;
END;
$$;
