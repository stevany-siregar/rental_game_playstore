"""Lapisan layanan: proses bisnis lintas tabel (memanggil PL/pgSQL)."""
from __future__ import annotations

from datetime import date
from decimal import Decimal

from .denda import DendaStandar, KebijakanDenda
from .models import ItemSewa, Penyewaan, ValidasiError


class PenyewaanService:
    def __init__(self, db, kebijakan_denda: KebijakanDenda | None = None):
        self.db = db
        self.kebijakan_denda = kebijakan_denda or DendaStandar()

    # ---------- logika murni (diuji unit test tanpa database) ----------
    @staticmethod
    def susun_penyewaan(id_pelanggan: int, items: list[ItemSewa], lama_sewa: int,
                        tgl_sewa: date) -> Penyewaan:
        if not items:
            raise ValidasiError("Transaksi minimal berisi satu unit")
        sewa = Penyewaan(id_pelanggan, tgl_sewa, lama_sewa)
        for it in items:
            sewa.tambah_item(it)
        return sewa

    def estimasi_denda(self, sewa: Penyewaan, tgl_kembali: date) -> Decimal:
        return self.kebijakan_denda.hitung(sewa, tgl_kembali)

    # ---------- proses transaksi (ACID di database) ----------
    def estimasi(self, kode_unit: list[str], lama_sewa: int) -> list[tuple]:
        with self.db.transaksi() as cur:
            cur.execute("SELECT * FROM fn_cek_estimasi_sewa(%s, %s)", (kode_unit, lama_sewa))
            return cur.fetchall()

    def sewa(self, no_hp: str, kode_unit: list[str], lama_sewa: int,
             tgl_sewa: date | None = None) -> int:
        with self.db.transaksi() as cur:
            cur.execute("CALL pr_buat_penyewaan(%s, %s, %s, %s, NULL)",
                        (no_hp, kode_unit, lama_sewa, tgl_sewa or date.today()))
            return cur.fetchone()[0]

    def kembalikan(self, id_sewa: int, tgl_kembali: date, unit_rusak: list[str] | None = None) -> None:
        faktor = getattr(self.kebijakan_denda, "faktor", Decimal("1.0"))
        with self.db.transaksi() as cur:
            cur.execute("CALL pr_proses_pengembalian(%s, %s, %s, %s)",
                        (id_sewa, tgl_kembali, unit_rusak or [], faktor))

    def daftar_terlambat(self, tgl_cek: date) -> list[tuple]:
        with self.db.transaksi() as cur:
            cur.execute("SELECT * FROM fn_daftar_keterlambatan(%s)", (tgl_cek,))
            return cur.fetchall()


class LaporanService:
    def __init__(self, db):
        self.db = db

    def pendapatan_per_konsol(self, awal: date, akhir: date) -> list[tuple]:
        with self.db.transaksi() as cur:
            cur.execute("SELECT * FROM fn_laporan_pendapatan_konsol(%s, %s)", (awal, akhir))
            return cur.fetchall()

    def rekomendasi_unit(self, awal: date, akhir: date) -> list[tuple]:
        with self.db.transaksi() as cur:
            cur.execute("SELECT * FROM fn_rekomendasi_unit_game(%s, %s)", (awal, akhir))
            return cur.fetchall()
