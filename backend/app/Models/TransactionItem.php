<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class TransactionItem extends Model
{
    use HasFactory;

    protected $table = 'detail_transaksi';

    protected $fillable = [
        'transaction_id',
        'product_id',
        'product_name',
        'price',
        'quantity',
        'note',
        'subtotal',
    ];

    protected function casts(): array
    {
        return ['price' => 'integer', 'quantity' => 'integer', 'subtotal' => 'integer'];
    }

    protected function transactionId(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?int => isset($attributes['transaksi_id'])
                ? (int) $attributes['transaksi_id']
                : null,
            set: fn (mixed $value): array => ['transaksi_id' => $value],
        );
    }

    protected function productId(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?int => isset($attributes['produk_id'])
                ? (int) $attributes['produk_id']
                : null,
            set: fn (mixed $value): array => ['produk_id' => $value],
        );
    }

    protected function productName(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['nama_produk'] ?? null,
            set: fn (string $value): array => ['nama_produk' => $value],
        );
    }

    protected function price(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['harga'] ?? 0),
            set: fn (int $value): array => ['harga' => $value],
        );
    }

    protected function quantity(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['jumlah'] ?? 0),
            set: fn (int $value): array => ['jumlah' => $value],
        );
    }

    protected function note(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['catatan'] ?? null,
            set: fn (?string $value): array => ['catatan' => $value],
        );
    }

    public function transaction(): BelongsTo
    {
        return $this->belongsTo(Transaction::class, 'transaksi_id');
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class, 'produk_id');
    }
}
