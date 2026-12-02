# Rumie Rumpi POS

Aplikasi Flutter kasir yang menggunakan REST API Laravel dan MySQL sebagai sumber data utama. Login awal: `admin` / `admin123` (akun dari seeder backend).

## Menjalankan backend dan aplikasi

1. Pastikan MySQL XAMPP aktif dan database `kasir_db` sudah dibuat.
2. Dari `backend/`, siapkan dan jalankan Laravel:

   ```powershell
   composer install
   Copy-Item .env.example .env
   php artisan key:generate
   php artisan migrate:fresh --seed
   php artisan storage:link
   php artisan serve --host=0.0.0.0
   ```

3. Di terminal lain, dari `rumirumpie/`:

   ```powershell
   flutter pub get
   flutter run
   ```

   URL default dipilih berdasarkan platform: emulator Android memakai `http://10.0.2.2:8000/api`; Chrome/Windows memakai `http://127.0.0.1:8000/api`.

## Mengganti base URL

Satu nilai konfigurasi ada di `lib/core/config/api_config.dart`. Override tanpa mengedit kode:

```powershell
flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api
```

Ganti alamat tersebut dengan IP laptop pada jaringan lokal untuk HP asli; backend harus berjalan dengan `--host=0.0.0.0` dan laptop/HP berada pada jaringan yang sama. Sertakan suffix `/api`.

Token Sanctum disimpan dengan `flutter_secure_storage`; data produk, stok, transaksi, dan laporan selalu dimuat dari backend. Harga, diskon akhir, total, serta kembalian transaksi yang disimpan dan dicetak berasal dari respons server. QRIS merupakan konfirmasi manual, bukan integrasi payment gateway.

## Validasi

```powershell
flutter analyze
flutter test
```
