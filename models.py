"""Model domain (entity). Pilar: abstraction, inheritance, encapsulation, polymorphism."""
from __future__ import annotations

import re
from abc import ABC, abstractmethod
from dataclasses import dataclass
from datetime import date, timedelta
from decimal import Decimal


class ValidasiError(ValueError):
    """Dilempar saat data melanggar aturan bisnis."""


class Entity(ABC):
    """Kelas dasar abstrak untuk semua entitas yang tersimpan di database."""

    def __init__(self, id_: int | None = None):
        self._id = id_

    @property
    def id(self) -> int | None:
        return self._id

    @id.setter
    def id(self, nilai: int) -> None:
        if self._id is not None:
            raise ValidasiError("ID entitas tidak boleh diubah setelah tersimpan")
        self._id = nilai

    @abstractmethod
    def deskripsi(self) -> str:
        """Ringkasan satu baris untuk ditampilkan di antarmuka (polymorphism)."""

    def __repr__(self) -> str:
        return f"<{type(self).__name__} {self.deskripsi()}>"


class Pelanggan(Entity):
    _POLA_HP = re.compile(r"^[0-9]{9,15}$")

    def __init__(self, nama: str, no_hp: str, alamat: str = "",
                 tgl_daftar: date | None = None, id_: int | None = None):
        super().__init__(id_)
        self.nama = nama
        self.no_hp = no_hp
        self.alamat = alamat
        self.tgl_daftar = tgl_daftar or date.today()

    @property
    def nama(self) -> str:
        return self._nama

    @nama.setter
    def nama(self, nilai: str) -> None:
        if not nilai or not nilai.strip():
            raise ValidasiError("Nama pelanggan wajib diisi")
        self._nama = nilai.strip()

    @property
    def no_hp(self) -> str:
        return self._no_hp

    @no_hp.setter
    def no_hp(self, nilai: str) -> None:
        if not self._POLA_HP.match(nilai or ""):
            raise ValidasiError(f"Nomor HP '{nilai}' tidak valid (harus 9-15 digit angka)")
        self._no_hp = nilai

    def deskripsi(self) -> str:
        return f"{self.nama} ({self.no_hp})"


class Konsol(Entity):
    def __init__(self, nama: str, tarif_per_hari: Decimal | int, id_: int | None = None):
        super().__init__(id_)
        self.nama = nama
        self.tarif_per_hari = tarif_per_hari

    @property
    def tarif_per_hari(self) -> Decimal:
        return self._tarif

    @tarif_per_hari.setter
    def tarif_per_hari(self, nilai) -> None:
        nilai = Decimal(str(nilai))
        if nilai <= 0:
            raise ValidasiError("Tarif per hari harus lebih dari 0")
        self._tarif = nilai

    def deskripsi(self) -> str:
        return f"{self.nama} - Rp{self.tarif_per_hari:,.0f}/hari"


class Game(Entity):
    RATING_VALID = (3, 7, 12, 16, 18)

    def __init__(self, judul: str, genre: str, rating_usia: int, id_konsol: int,
                 id_: int | None = None):
        super().__init__(id_)
        if rating_usia not in self.RATING_VALID:
            raise ValidasiError(f"Rating usia harus salah satu dari {self.RATING_VALID}")
        self.judul, self.genre, self.rating_usia, self.id_konsol = judul, genre, rating_usia, id_konsol

    def deskripsi(self) -> str:
        return f"{self.judul} [{self.genre}, {self.rating_usia}]"


class UnitGame(Entity):
    def __init__(self, id_game: int, kode_unit: str, kondisi: str = "baik",
                 status: str = "tersedia", id_: int | None = None):
        super().__init__(id_)
        if kondisi not in ("baik", "rusak") or status not in ("tersedia", "disewa"):
            raise ValidasiError("Kondisi/status unit tidak valid")
        self.id_game, self.kode_unit = id_game, kode_unit
        self._kondisi, self._status = kondisi, status

    @property
    def kondisi(self) -> str:
        return self._kondisi

    @property
    def status(self) -> str:
        return self._status

    def bisa_disewa(self) -> bool:
        return self._kondisi == "baik" and self._status == "tersedia"

    def tandai_disewa(self) -> None:
        if not self.bisa_disewa():
            raise ValidasiError(f"Unit {self.kode_unit} tidak dapat disewa "
                                f"(kondisi={self._kondisi}, status={self._status})")
        self._status = "disewa"

    def tandai_kembali(self, rusak: bool = False) -> None:
        self._status = "tersedia"
        if rusak:
            self._kondisi = "rusak"

    def deskripsi(self) -> str:
        return f"{self.kode_unit} ({self._kondisi}, {self._status})"


@dataclass(frozen=True)
class ItemSewa:
    """Satu baris detail penyewaan; tarif disalin saat transaksi (snapshot)."""
    kode_unit: str
    tarif_per_hari: Decimal


class Penyewaan(Entity):
    LAMA_MIN, LAMA_MAKS = 1, 14

    def __init__(self, id_pelanggan: int, tgl_sewa: date, lama_sewa: int,
                 items: list[ItemSewa] | None = None, tgl_kembali: date | None = None,
                 total_denda: Decimal = Decimal("0"), id_: int | None = None):
        super().__init__(id_)
        if not self.LAMA_MIN <= lama_sewa <= self.LAMA_MAKS:
            raise ValidasiError(f"Lama sewa harus {self.LAMA_MIN}-{self.LAMA_MAKS} hari")
        self.id_pelanggan, self.tgl_sewa, self.lama_sewa = id_pelanggan, tgl_sewa, lama_sewa
        self._items: list[ItemSewa] = list(items or [])
        self.tgl_kembali = tgl_kembali
        self.total_denda = Decimal(total_denda)

    @property
    def tgl_jatuh_tempo(self) -> date:
        return self.tgl_sewa + timedelta(days=self.lama_sewa)

    @property
    def items(self) -> tuple[ItemSewa, ...]:
        return tuple(self._items)          # read-only dari luar (encapsulation)

    def tambah_item(self, item: ItemSewa) -> None:
        if any(i.kode_unit == item.kode_unit for i in self._items):
            raise ValidasiError(f"Unit {item.kode_unit} sudah ada di transaksi")
        self._items.append(item)

    @property
    def total_biaya(self) -> Decimal:
        """Jumlah tarif harian semua unit x lama sewa."""
        return sum((i.tarif_per_hari for i in self._items), Decimal("0")) * self.lama_sewa

    def hari_telat(self, tgl: date) -> int:
        return max((tgl - self.tgl_jatuh_tempo).days, 0)

    @property
    def sudah_kembali(self) -> bool:
        return self.tgl_kembali is not None

    def deskripsi(self) -> str:
        return (f"#{self.id} {self.tgl_sewa} {self.lama_sewa} hari, {len(self._items)} unit, "
                f"Rp{self.total_biaya:,.0f}")
