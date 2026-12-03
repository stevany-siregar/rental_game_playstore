from datetime import date
from decimal import Decimal

import pytest

from rental_ps.models import ItemSewa, Konsol, Pelanggan, Penyewaan, UnitGame, ValidasiError


def test_pelanggan_no_hp_tidak_valid_ditolak():
    with pytest.raises(ValidasiError):
        Pelanggan("Andi", "12345")


def test_pelanggan_nama_kosong_ditolak():
    with pytest.raises(ValidasiError):
        Pelanggan("   ", "081234567890")


def test_id_entity_tidak_bisa_diubah_setelah_diisi():
    p = Pelanggan("Andi", "081234567890", id_=1)
    with pytest.raises(ValidasiError):
        p.id = 2


def test_konsol_tarif_harus_positif():
    with pytest.raises(ValidasiError):
        Konsol("PS5", 0)


@pytest.mark.parametrize("lama", [0, 15])
def test_lama_sewa_di_luar_1_14_ditolak(lama):
    with pytest.raises(ValidasiError):
        Penyewaan(1, date(2026, 12, 1), lama)


def test_total_biaya_jumlah_tarif_kali_lama():
    s = Penyewaan(1, date(2026, 12, 3), 3)
    s.tambah_item(ItemSewa("PS5-SPM2-01", Decimal("50000")))
    s.tambah_item(ItemSewa("PS4-GTS-01", Decimal("30000")))
    assert s.total_biaya == Decimal("240000")
    assert s.tgl_jatuh_tempo == date(2026, 12, 6)


def test_unit_sama_tidak_boleh_dua_kali_dalam_transaksi():
    s = Penyewaan(1, date(2026, 12, 3), 1)
    s.tambah_item(ItemSewa("PS5-GT7-01", Decimal("50000")))
    with pytest.raises(ValidasiError):
        s.tambah_item(ItemSewa("PS5-GT7-01", Decimal("50000")))


def test_items_read_only_dari_luar():
    s = Penyewaan(1, date(2026, 12, 3), 1, [ItemSewa("A", Decimal("1"))])
    assert isinstance(s.items, tuple)


def test_unit_rusak_tidak_bisa_disewa():
    u = UnitGame(1, "PS4-GTA5-02", kondisi="rusak")
    assert not u.bisa_disewa()
    with pytest.raises(ValidasiError):
        u.tandai_disewa()


def test_siklus_status_unit():
    u = UnitGame(1, "PS5-GT7-01")
    u.tandai_disewa()
    assert u.status == "disewa"
    u.tandai_kembali(rusak=True)
    assert (u.status, u.kondisi) == ("tersedia", "rusak")
