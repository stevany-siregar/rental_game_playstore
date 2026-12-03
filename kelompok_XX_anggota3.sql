/* =====================================================================
   kelompok_XX_<NIM_ANGGOTA_3>.sql
   Studi Kasus 4.3 : Laporan pendapatan per konsol dan rekomendasi
                     penambahan unit game untuk pemilik rental
   Pembuat         : [Nama Anggota 3]
   Prasyarat       : kelompok_XX_database.sql sudah dijalankan
   ===================================================================== */
SET search_path TO kelompok_xx;

/* fn_laporan_pendapatan_konsol
   Tujuan    : merekap pendapatan (sewa + denda) per konsol dari transaksi
               yang SUDAH dikembalikan dalam suatu periode, beserta
               kontribusinya terhadap total pendapatan
   Parameter : p_tgl_awal, p_tgl_akhir  date  rentang tanggal kembali
   Kembalian : tabel konsol, jumlah_transaksi, unit_disewa, pendapatan_sewa,
               pendapatan_denda, total_pendapatan, kontribusi_persen
   Catatan   : denda diambil dari detail_penyewaan (denda per unit),
               sehingga dapat langsung dijumlahkan per konsol.
   Pembuat   : [Nama Anggota 3] */
CREATE OR REPLACE FUNCTION fn_laporan_pendapatan_konsol(p_tgl_awal date, p_tgl_akhir date)
RETURNS TABLE (konsol varchar, jumlah_transaksi bigint, unit_disewa bigint,
               pendapatan_sewa numeric, pendapatan_denda numeric,
               total_pendapatan numeric, kontribusi_persen numeric)
AS $$
DECLARE
    v_grand_total numeric;
    r             record;
BEGIN
    IF p_tgl_awal IS NULL OR p_tgl_akhir IS NULL OR p_tgl_awal > p_tgl_akhir THEN
        RAISE EXCEPTION 'Periode tidak valid: % s.d. %', p_tgl_awal, p_tgl_akhir;
    END IF;

    -- total pendapatan seluruh konsol pada periode
    SELECT SUM(total_biaya + total_denda) INTO v_grand_total
    FROM penyewaan
    WHERE tgl_kembali BETWEEN p_tgl_awal AND p_tgl_akhir;

    IF v_grand_total IS NULL THEN
        RAISE NOTICE 'Tidak ada transaksi yang dikembalikan pada % s.d. %', p_tgl_awal, p_tgl_akhir;
        RETURN;
    END IF;

    -- hitung rekap untuk setiap konsol
    FOR r IN SELECT id_konsol, nama FROM konsol ORDER BY id_konsol LOOP
        SELECT COUNT(DISTINCT s.id_sewa),
               COUNT(*),
               SUM(d.tarif_harian * s.lama_sewa),
               SUM(d.denda)
        INTO jumlah_transaksi, unit_disewa, pendapatan_sewa, pendapatan_denda
        FROM penyewaan AS s
        INNER JOIN detail_penyewaan AS d ON s.id_sewa = d.id_sewa
        INNER JOIN unit_game AS u        ON d.id_unit = u.id_unit
        INNER JOIN game AS g             ON u.id_game = g.id_game
        WHERE g.id_konsol = r.id_konsol
          AND s.tgl_kembali BETWEEN p_tgl_awal AND p_tgl_akhir;

        IF unit_disewa > 0 THEN
            konsol            := r.nama;
            total_pendapatan  := pendapatan_sewa + pendapatan_denda;
            kontribusi_persen := ROUND(100 * total_pendapatan / v_grand_total, 1);
            RETURN NEXT;
        END IF;
    END LOOP;
END;
$$ LANGUAGE plpgsql;


/* fn_rekomendasi_unit_game
   Tujuan    : menghitung tingkat utilisasi tiap judul game (hari unit
               tersewa dibanding kapasitas unit layak dalam periode) dan
               memberi rekomendasi: tambah unit / pertahankan / promosikan
   Parameter : p_tgl_awal, p_tgl_akhir  date     periode analisis
               p_batas_tinggi           numeric  batas utilisasi (%) untuk
                                                 rekomendasi tambah unit
                                                 (default 40)
   Kembalian : tabel judul, konsol, unit_layak, hari_tersewa, kapasitas_hari,
               utilisasi_persen, potensi_pendapatan_per_unit, rekomendasi
   Pembuat   : [Nama Anggota 3] */
CREATE OR REPLACE FUNCTION fn_rekomendasi_unit_game(
    p_tgl_awal date, p_tgl_akhir date, p_batas_tinggi numeric DEFAULT 40)
RETURNS TABLE (judul varchar, konsol varchar, unit_layak int, hari_tersewa int,
               kapasitas_hari int, utilisasi_persen numeric,
               potensi_pendapatan_per_unit numeric, rekomendasi text)
AS $$
DECLARE
    cur_game CURSOR FOR
        SELECT g.id_game, g.judul, k.nama, k.tarif_per_hari
        FROM game AS g
        INNER JOIN konsol AS k ON g.id_konsol = k.id_konsol
        ORDER BY g.judul, k.nama;
    rec          record;
    r_sewa       record;
    v_jumlah_hari int;
    v_mulai      date;
    v_selesai    date;
    v_hari       int;
BEGIN
    IF p_tgl_awal IS NULL OR p_tgl_akhir IS NULL OR p_tgl_awal > p_tgl_akhir THEN
        RAISE EXCEPTION 'Periode tidak valid: % s.d. %', p_tgl_awal, p_tgl_akhir;
    END IF;
    IF p_batas_tinggi NOT BETWEEN 1 AND 100 THEN
        RAISE EXCEPTION 'Batas utilisasi % tidak valid (1-100)', p_batas_tinggi;
    END IF;
    v_jumlah_hari := p_tgl_akhir - p_tgl_awal + 1;

    OPEN cur_game;
    LOOP
        FETCH cur_game INTO rec;
        EXIT WHEN NOT FOUND;

        -- jumlah unit yang layak disewa (kondisi baik)
        SELECT COUNT(*) INTO unit_layak
        FROM unit_game
        WHERE id_game = rec.id_game AND kondisi = 'baik';

        -- jumlah hari unit game ini tersewa, dipotong sesuai periode
        hari_tersewa := 0;
        FOR r_sewa IN
            SELECT s.tgl_sewa, s.tgl_kembali
            FROM penyewaan AS s
            INNER JOIN detail_penyewaan AS d ON s.id_sewa = d.id_sewa
            INNER JOIN unit_game AS u        ON d.id_unit = u.id_unit
            WHERE u.id_game = rec.id_game
        LOOP
            -- tanggal mulai dihitung = yang lebih akhir dari tgl sewa / awal periode
            IF r_sewa.tgl_sewa > p_tgl_awal THEN
                v_mulai := r_sewa.tgl_sewa;
            ELSE
                v_mulai := p_tgl_awal;
            END IF;
            -- tanggal selesai = tgl kembali (atau akhir periode jika belum kembali)
            IF r_sewa.tgl_kembali IS NULL OR r_sewa.tgl_kembali > p_tgl_akhir + 1 THEN
                v_selesai := p_tgl_akhir + 1;
            ELSE
                v_selesai := r_sewa.tgl_kembali;
            END IF;

            v_hari := v_selesai - v_mulai;
            IF v_hari > 0 THEN
                hari_tersewa := hari_tersewa + v_hari;
            END IF;
        END LOOP;

        judul          := rec.judul;
        konsol         := rec.nama;
        kapasitas_hari := unit_layak * v_jumlah_hari;

        IF unit_layak = 0 THEN
            utilisasi_persen            := NULL;
            potensi_pendapatan_per_unit := NULL;
            rekomendasi := 'Semua unit rusak: perbaiki/ganti unit';
        ELSE
            utilisasi_persen := ROUND(100.0 * hari_tersewa / kapasitas_hari, 1);
            potensi_pendapatan_per_unit :=
                ROUND(hari_tersewa::numeric / unit_layak * rec.tarif_per_hari, 0);

            IF utilisasi_persen >= p_batas_tinggi THEN
                rekomendasi := 'Tambah unit';
            ELSIF hari_tersewa = 0 THEN
                rekomendasi := 'Tidak laku: promosikan/kurangi';
            ELSE
                rekomendasi := 'Pertahankan';
            END IF;
        END IF;

        RETURN NEXT;
    END LOOP;
    CLOSE cur_game;
END;
$$ LANGUAGE plpgsql;
