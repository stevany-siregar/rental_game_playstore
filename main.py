"""Antarmuka command-line Sistem Penyewaan PS Games.
Jalankan: python main.py   (atur RENTAL_DSN bila koneksi berbeda)"""
from datetime import date

from rental_ps.db import Database
from rental_ps.models import Pelanggan, ValidasiError
from rental_ps.repositories import (GameRepository, KonsolRepository,
                                    PelangganRepository, UnitGameRepository)
from rental_ps.services import LaporanService, PenyewaanService


def tgl(prompt: str) -> date:
    teks = input(f"{prompt} (YYYY-MM-DD, kosong = hari ini): ").strip()
    return date.fromisoformat(teks) if teks else date.today()


def tabel(baris):
    for b in baris:
        print("  " + " | ".join(str(x) for x in b))
    if not baris:
        print("  (tidak ada data)")


def main():
    db = Database()
    repo = {"pelanggan": PelangganRepository(db), "konsol": KonsolRepository(db),
            "game": GameRepository(db), "unit": UnitGameRepository(db)}
    sewa_svc, lap_svc = PenyewaanService(db), LaporanService(db)
    menu = {
        "1": "Daftar pelanggan", "2": "Tambah pelanggan", "3": "Hapus pelanggan",
        "4": "Katalog game & unit", "5": "Estimasi biaya sewa", "6": "Buat transaksi sewa",
        "7": "Daftar keterlambatan", "8": "Proses pengembalian",
        "9": "Laporan pendapatan per konsol", "10": "Rekomendasi unit game", "0": "Keluar"}
    while True:
        print("\n=== RENTAL PS GAMES ===")
        for k, v in menu.items():
            print(f"{k:>2}. {v}")
        pilih = input("Pilih: ").strip()
        try:
            if pilih == "1":
                for p in repo["pelanggan"].list():
                    print(" ", p.id, p.deskripsi())
            elif pilih == "2":
                p = repo["pelanggan"].create(Pelanggan(input("Nama: "), input("No HP: "), input("Alamat: ")))
                print("Tersimpan dengan id", p.id)
            elif pilih == "3":
                repo["pelanggan"].delete(int(input("ID pelanggan: ")))
                print("Terhapus")
            elif pilih == "4":
                for u in repo["unit"].list():
                    print(" ", u.deskripsi())
            elif pilih in ("5", "6"):
                kode = [k.strip() for k in input("Kode unit (pisahkan koma): ").split(",") if k.strip()]
                lama = int(input("Lama sewa (hari): "))
                if pilih == "5":
                    tabel(sewa_svc.estimasi(kode, lama))
                else:
                    id_sewa = sewa_svc.sewa(input("No HP pelanggan: "), kode, lama, tgl("Tanggal sewa"))
                    print("\n".join(db.notices()) or f"Transaksi #{id_sewa} tersimpan")
            elif pilih == "7":
                tabel(sewa_svc.daftar_terlambat(tgl("Tanggal cek")))
            elif pilih == "8":
                id_sewa = int(input("ID transaksi: "))
                rusak = [k.strip() for k in input("Kode unit rusak (opsional): ").split(",") if k.strip()]
                sewa_svc.kembalikan(id_sewa, tgl("Tanggal kembali"), rusak)
                print("\n".join(db.notices()))
            elif pilih == "9":
                tabel(lap_svc.pendapatan_per_konsol(tgl("Tanggal awal"), tgl("Tanggal akhir")))
            elif pilih == "10":
                tabel(lap_svc.rekomendasi_unit(tgl("Tanggal awal"), tgl("Tanggal akhir")))
            elif pilih == "0":
                break
        except ValidasiError as e:
            print("Input tidak valid:", e)
        except Exception as e:  # pesan RAISE EXCEPTION dari PL/pgSQL ditampilkan apa adanya
            print("Gagal:", str(e).split("\n")[0])


if __name__ == "__main__":
    main()
