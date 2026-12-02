<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class StockMovement extends Model
{
    use HasFactory;

    protected $table = 'pergerakan_stok';

    protected $fillable = [
        'product_id',
        'type',
        'quantity',
        'stock_after',
        'reference_id',
        'reason',
        'user_id',
    ];

    protected function casts(): array
    {
        return ['quantity' => 'integer', 'stock_after' => 'integer'];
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

    protected function type(): Attribute
    {
        // Nilai lokal diterjemahkan agar kontrak API tetap berbahasa Inggris.
        return Attribute::make(
            get: fn (mixed $value, array $attributes): string => self::apiType($attributes['jenis']),
            set: fn (string $value): array => ['jenis' => self::databaseType($value)],
        );
    }

    protected function quantity(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['jumlah'] ?? 0),
            set: fn (int $value): array => ['jumlah' => $value],
        );
    }

    protected function stockAfter(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['stok_setelah'] ?? 0),
            set: fn (int $value): array => ['stok_setelah' => $value],
        );
    }

    protected function referenceId(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?int => isset($attributes['referensi_id'])
                ? (int) $attributes['referensi_id']
                : null,
            set: fn (mixed $value): array => ['referensi_id' => $value],
        );
    }

    protected function reason(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['alasan'] ?? null,
            set: fn (?string $value): array => ['alasan' => $value],
        );
    }

    protected function userId(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?int => isset($attributes['pengguna_id'])
                ? (int) $attributes['pengguna_id']
                : null,
            set: fn (mixed $value): array => ['pengguna_id' => $value],
        );
    }

    public static function databaseType(string $type): string
    {
        return match ($type) {
            'in' => 'masuk',
            'sale' => 'penjualan',
            'damaged' => 'rusak',
            'cancel_return' => 'pembatalan',
            default => $type,
        };
    }

    private static function apiType(string $type): string
    {
        return match ($type) {
            'masuk' => 'in',
            'penjualan' => 'sale',
            'rusak' => 'damaged',
            'pembatalan' => 'cancel_return',
            default => $type,
        };
    }

    public function product(): BelongsTo
    {
        return $this->belongsTo(Product::class, 'produk_id');
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'pengguna_id');
    }
}
