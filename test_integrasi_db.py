"""Uji integrasi ke PostgreSQL sungguhan. Otomatis dilewati bila DB tidak tersedia.
Prasyarat: jalankan kelompok_XX_database.sql + ketiga file studi kasus terlebih dahulu."""
from datetime import date

import pytest

psycopg2 = pytest.importorskip("psycopg2")
from rental_ps.db import Database  # noqa: E402
from rental_ps.models import Pelanggan  # noqa: E402
from rental_ps.repositories import PelangganRepository  # noqa: E402
from rental_ps.services import LaporanService, PenyewaanService  # noqa: E402


@pytest.fixture
def db():
    Database.reset_instance()
    d = Database()
    try:
        d.conn
    except Exception:
        pytest.skip("PostgreSQL tidak tersedia")
    yield d
    d.conn.rollback()


def test_singleton(db):
    assert Database() is db


def test_crud_pelanggan(db):
    repo = PelangganRepository(db)
    p = repo.create(Pelanggan("Uji Coba", "089900001111", "Lab"))
    p.alamat = "Lab PBO"
    repo.update(p)
    assert repo.get(p.id).alamat == "Lab PBO"
    repo.delete(p.id)
    assert repo.get(p.id) is None


def test_sewa_gagal_tidak_meninggalkan_data(db):
    svc = PenyewaanService(db)
    with db.transaksi() as cur:
        cur.execute("SELECT COUNT(*) FROM penyewaan")
        sebelum = cur.fetchone()[0]
    with pytest.raises(psycopg2.Error):
        svc.sewa("081234567803", ["PS5-GOWR-01", "PS5-FC26-01"], 2, date(2026, 12, 3))
    with db.transaksi() as cur:
        cur.execute("SELECT COUNT(*) FROM penyewaan")
        assert cur.fetchone()[0] == sebelum
        cur.execute("SELECT status FROM unit_game WHERE kode_unit = 'PS5-GOWR-01'")
        assert cur.fetchone()[0] == "tersedia"


def test_laporan_pendapatan(db):
    baris = LaporanService(db).pendapatan_per_konsol(date(2026, 11, 1), date(2026, 11, 30))
    assert baris[0][0] == "PlayStation 5"
