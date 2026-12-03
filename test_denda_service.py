from contextlib import contextmanager
from datetime import date
from decimal import Decimal

import pytest

from rental_ps.denda import DendaDenganToleransi, DendaStandar
from rental_ps.models import ItemSewa, ValidasiError
from rental_ps.services import PenyewaanService


def sewa_contoh():
    # transaksi #19 di data sampel: 2 unit PS5, sewa 24 Nov, 3 hari -> jatuh tempo 27 Nov
    return PenyewaanService.susun_penyewaan(
        8, [ItemSewa("PS5-FC26-01", Decimal("50000")), ItemSewa("PS5-GT7-01", Decimal("50000"))],
        3, date(2026, 11, 24))


def test_denda_standar_sesuai_aturan_bisnis():
    # 1.0 x (50.000 + 50.000) x 6 hari = 600.000 (sama dengan hasil pr_proses_pengembalian)
    assert DendaStandar("1.0").hitung(sewa_contoh(), date(2026, 12, 3)) == Decimal("600000")


def test_tidak_ada_denda_bila_tepat_waktu_atau_lebih_awal():
    assert DendaStandar().hitung(sewa_contoh(), date(2026, 11, 27)) == 0
    assert DendaStandar().hitung(sewa_contoh(), date(2026, 11, 25)) == 0


def test_denda_dengan_toleransi_polimorfik():
    # 6 hari telat - 1 hari toleransi = 5 hari -> 1.0 x 100.000 x 5
    assert DendaDenganToleransi("1.0", 1).hitung(sewa_contoh(), date(2026, 12, 3)) == Decimal("500000")


def test_faktor_denda_tidak_valid():
    with pytest.raises(ValueError):
        DendaStandar("0")


def test_transaksi_tanpa_unit_ditolak():
    with pytest.raises(ValidasiError):
        PenyewaanService.susun_penyewaan(1, [], 2, date(2026, 12, 3))


class FakeDb:
    """Test double: mencatat perintah SQL tanpa koneksi database sungguhan."""
    def __init__(self, hasil=None, gagal=False):
        self.perintah, self.hasil, self.gagal = [], hasil, gagal
        self.commit = self.rollback = 0

    @contextmanager
    def transaksi(self):
        db = self

        class Cur:
            def execute(self, sql, params=None):
                db.perintah.append((sql, params))
                if db.gagal:
                    raise RuntimeError("Unit sedang disewa")

            def fetchone(self):
                return db.hasil

        try:
            yield Cur()
            self.commit += 1
        except Exception:
            self.rollback += 1
            raise


def test_service_sewa_memanggil_procedure_dan_commit():
    db = FakeDb(hasil=(23,))
    id_sewa = PenyewaanService(db).sewa("081234567811", ["PS5-SPM2-01"], 3, date(2026, 12, 3))
    assert id_sewa == 23 and db.commit == 1
    assert db.perintah[0][0].startswith("CALL pr_buat_penyewaan")


def test_service_rollback_bila_procedure_gagal():
    db = FakeDb(gagal=True)
    with pytest.raises(RuntimeError):
        PenyewaanService(db).sewa("081234567803", ["PS5-FC26-01"], 2)
    assert db.rollback == 1 and db.commit == 0


def test_kembalikan_meneruskan_faktor_dari_strategy():
    db = FakeDb()
    PenyewaanService(db, DendaStandar("2")).kembalikan(19, date(2026, 12, 3))
    assert db.perintah[0][1][3] == Decimal("2")
