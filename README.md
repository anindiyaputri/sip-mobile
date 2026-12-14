# SIP Mobile — Sistem Informasi Perpustakaan Sekolah

Aplikasi mobile perpustakaan sekolah berbasis Android yang dibangun menggunakan **Flutter**, **Dart**, dan **SQLite** (mode *offline*). Seluruh alur aplikasi diselaraskan dengan **Proposal V2 & PRD SIP-Sekolah Mobile**.

## Akun Demo (Seed Awal)

| Peran | Email / Username | Kata Sandi | Hak Akses |
|---|---|---|---|
| **Petugas** | `petugas@email.com` | `petugas123` | Dashboard, Kelola Buku, Kelola Anggota, Transaksi (Pinjam & Kembali), Laporan PDF, Kelola Akun, Cadangan & Pemulihan Database |
| **Siswa** | `siswa@email.com` | `siswa123` | Dashboard, Katalog & Pencarian Buku, Detail Stok, Status Peminjaman (hanya lihat), Profil & Ubah Kata Sandi |

> Catatan: Akun demo hanya diisi satu kali saat database masih kosong. Perubahan kata sandi atau akun baru tidak akan tertimpa saat aplikasi dibuka ulang.

## Fitur Utama

- **Autentikasi Lokal (SQLite):** Hashing PBKDF2-SHA256 dengan *salt* acak per akun serta fitur ubah kata sandi mandiri.
- **Manajemen Buku & Anggota:** CRUD lengkap dengan dialog konfirmasi hapus, atribut **Tipe Anggota** (`Siswa`/`Guru`) & **Kelas**, serta validasi stok otomatis.
- **Transaksi Peminjaman & Pengembalian:** Dicatat oleh **Petugas** (mencatat ID Petugas pencatat pada setiap transaksi) dengan validasi stok dan pencegahan pengembalian ganda.
- **Status Peminjaman (Siswa):** Memantau buku yang sedang dipinjam, batas pengembalian, status terlambat, dan riwayat pengembalian.
- **Laporan Harian & Bulanan + Ekspor PDF:** Rekap transaksi, buku, dan anggota dengan filter periode, status, serta ekspor/cetak PDF.
- **Cadangan & Pemulihan Lokal:** Ekspor dan impor database lokal dalam format JSON.

## Arsitektur Kode

```text
lib/
├── main.dart                         # Entry point aplikasi
├── app.dart                          # Konfigurasi MaterialApp
├── theme/app_theme.dart              # Sistem desain & ThemeData terpusat
├── data/seed_data.dart               # Data awal (31 buku & 2 anggota)
├── models/                           # Model domain (Book, Member, Loan, UserProfile, LoanReport)
├── controllers/library_controller.dart # Business Logic Layer (ChangeNotifier)
├── services/                         # Data Access Layer (SQLite v2, Auth, PDF, Profil)
├── pages/                            # Presentation Layer (Login, Dashboard, Buku, Anggota, Transaksi, Laporan, Profil)
├── widgets/                          # Komponen UI & form dialog bersama
└── utils/                            # Helper format tanggal & pesan error
```

## Menjalankan & Pengujian

```bash
flutter pub get
flutter analyze
flutter test -j 1
flutter build apk --release
```

Identitas aplikasi Android:
- **Application ID / Namespace:** `com.sipsekolah.mobile`
- **Label Aplikasi:** `SIP Mobile`
