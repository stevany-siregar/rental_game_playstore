"""Koneksi database (Singleton) + context manager transaksi (ACID)."""
from __future__ import annotations

import os
from contextlib import contextmanager


class Database:
    _instance: "Database | None" = None

    def __new__(cls, *args, **kwargs):
        if cls._instance is None:
            cls._instance = super().__new__(cls)
            cls._instance._conn = None
        return cls._instance

    def __init__(self, dsn: str | None = None):
        self._dsn = dsn or os.getenv(
            "RENTAL_DSN", "dbname=postgres user=postgres host=localhost options='-c search_path=kelompok_xx'")

    @property
    def conn(self):
        if self._conn is None or self._conn.closed:
            import psycopg2
            self._conn = psycopg2.connect(self._dsn)
        return self._conn

    @contextmanager
    def transaksi(self):
        """COMMIT bila semua langkah sukses, ROLLBACK bila ada error (atomicity)."""
        cur = self.conn.cursor()
        try:
            yield cur
            self.conn.commit()
        except Exception:
            self.conn.rollback()
            raise
        finally:
            cur.close()

    def notices(self) -> list[str]:
        n = [x.strip() for x in self.conn.notices]
        self.conn.notices.clear()
        return n

    @classmethod
    def reset_instance(cls) -> None:
        cls._instance = None
