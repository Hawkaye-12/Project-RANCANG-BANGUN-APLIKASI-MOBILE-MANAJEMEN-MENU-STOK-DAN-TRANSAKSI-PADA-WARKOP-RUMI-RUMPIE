# POS API

Semua respons memakai pembungkus:

```json
{"success":true,"message":"...","data":{}}
```

Nama tabel dan kolom internal database menggunakan Bahasa Indonesia, tetapi field JSON dan nilai enum API tetap seperti contoh-contoh di bawah. Contohnya, `produk.nama` dikembalikan sebagai `name`, dan nilai status database `selesai` dikembalikan sebagai `completed`.

Pemetaan kolom database ke kontrak API:

| Tabel | Kolom database | Field API |
|---|---|---|
| `pengguna` | `nama` | `name` |
| `kategori` | `nama` | `name` |
| `produk` | `kategori_id`, `nama`, `harga`, `path_gambar`, `stok`, `stok_minimum`, `aktif` | `category_id`, `name`, `price`, `image_url`, `stock`, `min_stock`, `is_active` |
| `transaksi` | `kode`, `pengguna_id`, `jenis_pesanan`, `nomor_meja`, `jenis_diskon`, `nilai_diskon`, `jumlah_diskon`, `metode_bayar`, `uang_diterima`, `kembalian`, `dibatalkan_pada`, `alasan_batal` | `code`, `user_id`, `order_type`, `table_number`, `discount_type`, `discount_value`, `discount_amount`, `payment_method`, `amount_paid`, `change_amount`, `cancelled_at`, `cancel_reason` |
| `detail_transaksi` | `transaksi_id`, `produk_id`, `nama_produk`, `harga`, `jumlah`, `catatan` | `transaction_id`, `product_id`, `product_name`, `price`, `quantity`, `note` |
| `pergerakan_stok` | `produk_id`, `jenis`, `jumlah`, `stok_setelah`, `referensi_id`, `alasan`, `pengguna_id` | `product_id`, `type`, `quantity`, `stock_after`, `reference_id`, `reason`, `user_id` |
| `urutan_transaksi` | `sequence_date`, `last_number` | Internal; tidak dikirim |

Enum yang disimpan berbeda dari kontrak API: `makan_di_tempat`/`bawa_pulang` menjadi `dine_in`/`take_away`, `tunai` menjadi `cash`, `selesai`/`dibatalkan` menjadi `completed`/`cancelled`, dan `masuk`/`penjualan`/`rusak`/`pembatalan` menjadi `in`/`sale`/`damaged`/`cancel_return`.

Kesalahan memakai `success: false`, `message`, dan `errors`. Validasi mengembalikan HTTP 422; login gagal 401; resource yang tidak ada 404. Kecuali `POST /api/login`, semua endpoint memerlukan `Authorization: Bearer <token>` dan `Accept: application/json`.

Login:

```http
POST /api/login
Content-Type: application/json

{"username":"admin","password":"admin123"}
```

```json
{"success":true,"message":"Login berhasil.","data":{"token":"1|...","user":{"id":1,"name":"Administrator","username":"admin"}}}
```

## Auth

| Method | Path | Keterangan |
|---|---|---|
| POST | `/api/login` | Membuat token |
| POST | `/api/logout` | Mencabut token saat ini |
| GET | `/api/me` | Pengguna dari token |

## Kategori

| Method | Path | Keterangan |
|---|---|---|
| GET | `/api/categories` | Daftar kategori |
| POST | `/api/categories` | Buat `{"name":"Kopi"}` |
| PUT | `/api/categories/{id}` | Ganti `{"name":"Minuman"}` |
| DELETE | `/api/categories/{id}` | Gagal 422 jika masih dipakai produk |

## Produk

| Method | Path | Keterangan |
|---|---|---|
| GET | `/api/products?category_id=1&search=kopi&page=1&per_page=20` | Hanya produk aktif; filter dan paginasi |
| POST | `/api/products` | Multipart: `category_id`, `name`, `price`, `stock`, `min_stock`, `is_active`, `image` |
| GET | `/api/products/{id}` | Detail |
| PUT | `/api/products/{id}` | Multipart field yang diubah; foto JPG/PNG maks. 2 MB (`POST` + `_method=PUT` untuk multipart PHP) |
| DELETE | `/api/products/{id}` | Hapus permanen jika belum punya histori; jika sudah dipakai transaksi/pergerakan stok, nonaktifkan agar riwayat tetap utuh |

Contoh item produk memakai `price` rupiah integer. URL foto publik dikembalikan sebagai `image_url`.
Penghapusan permanen juga menghapus foto. Penghapusan produk ber-riwayat tetap merespons `200` dengan `success: true` dan pesan bahwa produk dinonaktifkan. Jika penghapusan permanen ditolak constraint database, respons `409` berisi `success: false` dan `message`.

## Stok

| Method | Path | Keterangan |
|---|---|---|
| GET | `/api/stock?page=1&per_page=20` | Hanya produk aktif dan `stock_status` (`aman`, `menipis`, `habis`) |
| POST | `/api/stock/in` | `{"product_id":1,"quantity":5,"reason":"Restock"}` |
| POST | `/api/stock/damaged` | `{"product_id":1,"quantity":1,"reason":"Kemasan rusak"}` |
| GET | `/api/stock/movements?product_id=1&type=sale&date_from=2026-10-01&date_to=2026-10-31&page=1&per_page=20` | Riwayat dan filter |

Jenis pergerakan: `in`, `sale`, `damaged`, `cancel_return`. Jumlah penjualan disimpan negatif; jumlah stok masuk/rusak-kembali disimpan positif.

## Transaksi

| Method | Path | Keterangan |
|---|---|---|
| POST | `/api/transactions` | Buat transaksi dan kurangi stok secara atomik |
| GET | `/api/transactions?date_from=2026-10-01&date_to=2026-10-31&status=completed&page=1&per_page=20` | Riwayat terpaginasikan |
| GET | `/api/transactions/{id}` | Detail beserta item |
| POST | `/api/transactions/{id}/cancel` | Wajib `{"cancel_reason":"Salah input"}`; stok dikembalikan |

Contoh pembuatan transaksi:

```json
{
  "order_type":"dine_in",
  "table_number":"5",
  "items":[{"product_id":1,"quantity":2,"note":"Less sugar"}],
  "discount_type":"nominal",
  "discount_value":2000,
  "payment_method":"cash",
  "amount_paid":50000
}
```

Nilai `price`, subtotal, diskon akhir, total, dan kembalian dihitung server. Diskon memakai `none`, `nominal`, atau `percent` (maksimum 100). Pembayaran memakai `cash` atau `qris`; pembayaran tunai wajib mencukupi total. Kode transaksi berformat `TRX-YYYYMMDD-0001`.

## Laporan

| Method | Path | Keterangan |
|---|---|---|
| GET | `/api/reports/daily?date=2026-10-30` | Pendapatan, jumlah transaksi selesai, 5 produk terlaris |
| GET | `/api/reports/sales?range=weekly` | Jumlah dan pendapatan per hari untuk 7/30 hari (`weekly`/`monthly`) |

Hanya transaksi `completed` yang dihitung; daftar produk terlaris hanya memuat produk yang masih aktif. Detail riwayat transaksi tetap memakai nama produk yang disimpan saat transaksi dibuat.

Seluruh nilai uang dan jumlah pada respons produk, stok, transaksi, serta laporan dikirim sebagai angka integer JSON, termasuk hasil agregasi laporan.
