"""Strategy pattern untuk kebijakan denda keterlambatan."""
from __future__ import annotations

from abc import ABC, abstractmethod
from datetime import date
from decimal import Decimal

from .models import Penyewaan


class KebijakanDenda(ABC):
    @abstractmethod
    def hitung(self, sewa: Penyewaan, tgl_kembali: date) -> Decimal:
        """Total denda untuk seluruh unit dalam transaksi."""


class DendaStandar(KebijakanDenda):
    """Aturan bisnis: denda per unit = faktor x tarif harian x hari telat."""

    def __init__(self, faktor: Decimal | str = "1.0"):
        self.faktor = Decimal(str(faktor))
        if self.faktor <= 0:
            raise ValueError("Faktor denda harus > 0")

    def _hari_dikenakan(self, sewa: Penyewaan, tgl_kembali: date) -> int:
        return sewa.hari_telat(tgl_kembali)

    def hitung(self, sewa: Penyewaan, tgl_kembali: date) -> Decimal:
        hari = self._hari_dikenakan(sewa, tgl_kembali)
        return sum((self.faktor * i.tarif_per_hari * hari for i in sewa.items), Decimal("0"))


class DendaDenganToleransi(DendaStandar):
    """Variasi promo: N hari pertama keterlambatan dibebaskan (override)."""

    def __init__(self, faktor: Decimal | str = "1.0", hari_toleransi: int = 1):
        super().__init__(faktor)
        self.hari_toleransi = hari_toleransi

    def _hari_dikenakan(self, sewa: Penyewaan, tgl_kembali: date) -> int:
        return max(super()._hari_dikenakan(sewa, tgl_kembali) - self.hari_toleransi, 0)
