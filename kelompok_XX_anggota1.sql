/* =====================================================================
   kelompok_XX_<NIM_ANGGOTA_1>.sql
   Studi Kasus 4.1 : Pencatatan transaksi sewa multi-unit untuk kasir
   Pembuat         : [Nama Anggota 1]
   Prasyarat       : kelompok_XX_database.sql sudah dijalankan
   ===================================================================== */
SET search_path TO kelompok_xx;

/* fn_cek_estimasi_sewa
   Tujuan    : memeriksa kelayakan setiap unit yang diminta pelanggan dan
               menghitung estimasi biaya sewanya SEBELUM transaksi dibuat
   Parameter : p_kode_unit  text[]  daftar kode unit yang ingin disewa
               p_lama_sewa  int     lama sewa dalam hari (1 s.d. batas pengaturan)
   Kembalian : tabel kode_unit, judul, konsol, tarif_per_hari, subtotal,
               keterangan ('OK' atau alasan unit tidak bisa disewa)
   Pembuat   : [Nama Anggota 1] */
CREATE OR REPLACE FUNCTION fn_cek_estimasi_sewa(p_kode_unit text[], p_lama_sewa int)
RETURNS TABLE (kode_unit varchar, judul varchar, konsol varchar,
               tarif_per_hari numeric, subtotal numeric, keterangan text)
AS $$
DECLARE
    v_kode    varchar;
    v_judul   varchar;
    v_konsol  varchar;
    v_tarif   numeric;
    v_kondisi varchar;
    v_status  varchar;
    v_maks    int;
BEGIN
    -- batas maksimal lama sewa diambil dari tabel pengaturan
    SELECT maks_hari_sewa INTO v_maks FROM pengaturan WHERE id_pengaturan = 1;

    -- validasi parameter
    IF p_kode_unit IS NULL OR array_length(p_kode_unit, 1) IS NULL THEN
        RAISE EXCEPTION 'Daftar unit tidak boleh kosong (minimal 1 unit per transaksi)';
    END IF;
    IF p_lama_sewa IS NULL OR p_lama_sewa < 1 OR p_lama_sewa > v_maks THEN
        RAISE EXCEPTION 'Lama sewa % hari tidak valid (harus 1-% hari)', p_lama_sewa, v_maks;
    END IF;

    -- periksa unit satu per satu
    FOR i IN 1..array_length(p_kode_unit, 1) LOOP
        v_kode := p_kode_unit[i];

        SELECT g.judul, k.nama, k.tarif_per_hari, u.kondisi, u.status
        INTO v_judul, v_konsol, v_tarif, v_kondisi, v_status
        FROM unit_game AS u
        INNER JOIN game AS g   ON u.id_game = g.id_game
        INNER JOIN konsol AS k ON g.id_konsol = k.id_konsol
        WHERE u.kode_unit = v_kode;

        kode_unit      := v_kode;
        judul          := v_judul;
        konsol         := v_konsol;
        tarif_per_hari := v_tarif;
        subtotal       := 0;

        IF NOT FOUND THEN
            judul := NULL; konsol := NULL; tarif_per_hari := NULL;
            keterangan := 'Kode unit tidak ditemukan';
        ELSIF v_kondisi = 'rusak' THEN
            keterangan := 'Unit rusak, tidak boleh disewa';
        ELSIF v_status = 'disewa' THEN
            keterangan := 'Unit sedang disewa';
        ELSE
            subtotal   := v_tarif * p_lama_sewa;
            keterangan := 'OK';
        END IF;

        RETURN NEXT;
    END LOOP;
END;
$$ LANGUAGE plpgsql;


/* pr_buat_penyewaan
   Tujuan    : mencatat satu transaksi sewa (header + detail), menyalin
               tarif konsol ke detail, mengubah status unit menjadi
               'disewa', dan menghitung total biaya. Seluruh langkah
               berjalan dalam satu transaksi: jika satu unit gagal,
               seluruh transaksi dibatalkan (atomik).
   Parameter : p_no_hp      varchar  nomor HP pelanggan terdaftar
               p_kode_unit  text[]   daftar kode unit yang disewa
               p_lama_sewa  int      lama sewa (1 s.d. batas pengaturan)
               p_tgl_sewa   date     tanggal sewa (default hari ini)
               p_id_sewa    int      INOUT, berisi id transaksi baru
   Pembuat   : [Nama Anggota 1] */
CREATE OR REPLACE PROCEDURE pr_buat_penyewaan(
    p_no_hp     varchar,
    p_kode_unit text[],
    p_lama_sewa int,
    p_tgl_sewa  date DEFAULT CURRENT_DATE,
    INOUT p_id_sewa int DEFAULT NULL)
LANGUAGE plpgsql AS $$
DECLARE
    v_id_pelanggan int;
    v_nama         varchar;
    v_id_unit      int;
    v_tarif        numeric;
    v_total        numeric := 0;
    r              record;
BEGIN
    -- 1) pelanggan wajib terdaftar
    SELECT id_pelanggan, nama INTO v_id_pelanggan, v_nama
    FROM pelanggan
    WHERE no_hp = p_no_hp;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Pelanggan dengan no HP % belum terdaftar', p_no_hp;
    END IF;

    -- 2) semua unit harus layak disewa (fungsi juga memvalidasi lama sewa)
    FOR r IN SELECT * FROM fn_cek_estimasi_sewa(p_kode_unit, p_lama_sewa) LOOP
        IF r.keterangan <> 'OK' THEN
            RAISE EXCEPTION 'Transaksi dibatalkan: % (%)', r.kode_unit, r.keterangan;
        END IF;
    END LOOP;

    -- 3) simpan header transaksi (jatuh tempo diisi oleh trigger)
    INSERT INTO penyewaan (id_pelanggan, tgl_sewa, lama_sewa)
    VALUES (v_id_pelanggan, p_tgl_sewa, p_lama_sewa)
    RETURNING id_sewa INTO p_id_sewa;

    -- 4) simpan detail per unit, salin tarif, lalu ubah status unit
    FOR i IN 1..array_length(p_kode_unit, 1) LOOP
        SELECT u.id_unit, k.tarif_per_hari INTO v_id_unit, v_tarif
        FROM unit_game AS u
        INNER JOIN game AS g   ON u.id_game = g.id_game
        INNER JOIN konsol AS k ON g.id_konsol = k.id_konsol
        WHERE u.kode_unit = p_kode_unit[i];

        INSERT INTO detail_penyewaan (id_sewa, id_unit, tarif_harian)
        VALUES (p_id_sewa, v_id_unit, v_tarif);

        -- hanya berhasil bila unit masih tersedia (mencegah sewa ganda)
        UPDATE unit_game SET status = 'disewa'
        WHERE id_unit = v_id_unit AND status = 'tersedia';

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Unit % baru saja disewa pelanggan lain', p_kode_unit[i];
        END IF;

        v_total := v_total + v_tarif * p_lama_sewa;
    END LOOP;

    -- 5) total biaya = jumlah tarif harian semua unit x lama sewa
    UPDATE penyewaan SET total_biaya = v_total WHERE id_sewa = p_id_sewa;

    RAISE NOTICE 'Transaksi #% untuk % berhasil: % unit, % hari, total Rp %, jatuh tempo %',
        p_id_sewa, v_nama, array_length(p_kode_unit, 1), p_lama_sewa, v_total,
        p_tgl_sewa + p_lama_sewa;
END;
$$;
