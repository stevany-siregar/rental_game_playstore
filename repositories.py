"""Repository pattern + Template Method untuk operasi CRUD semua entitas."""
from __future__ import annotations

from abc import ABC, abstractmethod
from typing import Generic, TypeVar

from .models import Entity, Game, Konsol, Pelanggan, UnitGame

T = TypeVar("T", bound=Entity)


class BaseRepository(ABC, Generic[T]):
    """CRUD generik. Subclass cukup mendefinisikan tabel, kolom, dan pemetaan."""
    tabel: str
    pk: str
    kolom: tuple[str, ...]

    def __init__(self, db):
        self.db = db

    @abstractmethod
    def _ke_entity(self, baris: tuple) -> T: ...

    @abstractmethod
    def _ke_nilai(self, e: T) -> tuple: ...

    def create(self, e: T) -> T:
        sql = (f"INSERT INTO {self.tabel} ({', '.join(self.kolom)}) "
               f"VALUES ({', '.join(['%s'] * len(self.kolom))}) RETURNING {self.pk}")
        with self.db.transaksi() as cur:
            cur.execute(sql, self._ke_nilai(e))
            e.id = cur.fetchone()[0]
        return e

    def get(self, id_: int) -> T | None:
        with self.db.transaksi() as cur:
            cur.execute(f"SELECT {self.pk}, {', '.join(self.kolom)} FROM {self.tabel} "
                        f"WHERE {self.pk} = %s", (id_,))
            baris = cur.fetchone()
        return self._ke_entity(baris) if baris else None

    def list(self) -> list[T]:
        with self.db.transaksi() as cur:
            cur.execute(f"SELECT {self.pk}, {', '.join(self.kolom)} FROM {self.tabel} ORDER BY {self.pk}")
            return [self._ke_entity(b) for b in cur.fetchall()]

    def update(self, e: T) -> None:
        set_ = ", ".join(f"{k} = %s" for k in self.kolom)
        with self.db.transaksi() as cur:
            cur.execute(f"UPDATE {self.tabel} SET {set_} WHERE {self.pk} = %s",
                        (*self._ke_nilai(e), e.id))

    def delete(self, id_: int) -> None:
        with self.db.transaksi() as cur:
            cur.execute(f"DELETE FROM {self.tabel} WHERE {self.pk} = %s", (id_,))


class PelangganRepository(BaseRepository[Pelanggan]):
    tabel, pk, kolom = "pelanggan", "id_pelanggan", ("nama", "no_hp", "alamat", "tgl_daftar")

    def _ke_entity(self, b):
        return Pelanggan(b[1], b[2], b[3] or "", b[4], id_=b[0])

    def _ke_nilai(self, e):
        return (e.nama, e.no_hp, e.alamat, e.tgl_daftar)


class KonsolRepository(BaseRepository[Konsol]):
    tabel, pk, kolom = "konsol", "id_konsol", ("nama", "tarif_per_hari")

    def _ke_entity(self, b):
        return Konsol(b[1], b[2], id_=b[0])

    def _ke_nilai(self, e):
        return (e.nama, e.tarif_per_hari)


class GameRepository(BaseRepository[Game]):
    tabel, pk, kolom = "game", "id_game", ("judul", "genre", "rating_usia", "id_konsol")

    def _ke_entity(self, b):
        return Game(b[1], b[2], b[3], b[4], id_=b[0])

    def _ke_nilai(self, e):
        return (e.judul, e.genre, e.rating_usia, e.id_konsol)


class UnitGameRepository(BaseRepository[UnitGame]):
    tabel, pk, kolom = "unit_game", "id_unit", ("id_game", "kode_unit", "kondisi", "status")

    def _ke_entity(self, b):
        return UnitGame(b[1], b[2], b[3], b[4], id_=b[0])

    def _ke_nilai(self, e):
        return (e.id_game, e.kode_unit, e.kondisi, e.status)
