# Rumie Rumpi POS API

Backend REST API kasir memakai Laravel 12, PHP 8.2+, MySQL, dan Laravel Sanctum. Semua uang dikirim sebagai rupiah bilangan bulat. Tidak ada role atau gateway QRIS; QRIS pada versi ini hanya merekam pembayaran yang sudah dikonfirmasi manual.

Tabel domain memakai nama Bahasa Indonesia: `pengguna`, `kategori`, `produk`, `transaksi`, `detail_transaksi`, `pergerakan_stok`, dan `urutan_transaksi`. Nama kolom dan enum yang dipetakan ke API tetap kompatibel; misalnya database menyimpan status `selesai`, sedangkan API mengirim `completed`.

## Persiapan

1. Pastikan PHP 8.2+, ekstensi `pdo_mysql`, Composer, dan MySQL XAMPP aktif.
2. Buat database kosong `kasir_db` di phpMyAdmin, lalu dari folder `backend` jalankan:

   ```powershell
   composer install
   Copy-Item .env.example .env
   ```

3. Isi koneksi di `.env` (XAMPP default: host `127.0.0.1`, port `3306`, database `kasir_db`, user `root`, password kosong).
4. Jalankan:

   ```powershell
   php artisan key:generate
   php artisan migrate:fresh --seed
   php artisan storage:link
   php artisan serve --host=0.0.0.0
   ```

   API tersedia di `http://127.0.0.1:8000/api`. Seed membuat akun `admin` / `admin123`, 3 kategori, dan 12 produk contoh. Ganti kata sandi seed sebelum penggunaan di lingkungan produksi.

## Tes

```powershell
php artisan test
```

Tes feature memakai SQLite in-memory, sehingga tidak mengubah database MySQL. Uji migrasi produksi/dev dengan MySQL lewat `php artisan migrate:fresh --seed`.

## Asumsi

- `table_number` wajib untuk `dine_in` dan diabaikan pada `take_away`.
- Persentase diskon dibulatkan ke bawah ke rupiah penuh. Diskon nominal divalidasi terhadap subtotal hasil kalkulasi server.
- QRIS dianggap telah dikonfirmasi manual; nominal yang dicatat adalah total server dan kembalian nol.
- Produk yang sudah memiliki item transaksi atau pergerakan stok dinonaktifkan saat dihapus untuk mempertahankan histori.
- Laporan mingguan dan bulanan memakai 7 atau 30 hari terakhir, termasuk hari ini, berdasarkan zona waktu `APP_TIMEZONE`.
- CORS mengizinkan semua origin untuk pengembangan Flutter/Chrome; batasi `allowed_origins` sebelum deployment.

Endpoint dan contoh payload ada di [API.md](./API.md).
