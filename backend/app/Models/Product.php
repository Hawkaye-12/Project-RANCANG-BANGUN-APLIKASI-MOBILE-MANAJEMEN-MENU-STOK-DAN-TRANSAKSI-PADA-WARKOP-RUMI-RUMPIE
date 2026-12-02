<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Product extends Model
{
    use HasFactory;

    protected $table = 'produk';

    protected $fillable = [
        'category_id',
        'name',
        'price',
        'image_path',
        'stock',
        'min_stock',
        'is_active',
    ];

    protected function casts(): array
    {
        return [
            'price' => 'integer',
            'stock' => 'integer',
            'min_stock' => 'integer',
            'is_active' => 'boolean',
        ];
    }

    protected function categoryId(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?int => isset($attributes['kategori_id'])
                ? (int) $attributes['kategori_id']
                : null,
            set: fn (mixed $value): array => ['kategori_id' => $value],
        );
    }

    protected function name(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['nama'] ?? null,
            set: fn (string $value): array => ['nama' => $value],
        );
    }

    protected function price(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['harga'] ?? 0),
            set: fn (int $value): array => ['harga' => $value],
        );
    }

    protected function imagePath(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['path_gambar'] ?? null,
            set: fn (?string $value): array => ['path_gambar' => $value],
        );
    }

    protected function stock(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['stok'] ?? 0),
            set: fn (int $value): array => ['stok' => $value],
        );
    }

    protected function minStock(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['stok_minimum'] ?? 5),
            set: fn (int $value): array => ['stok_minimum' => $value],
        );
    }

    protected function isActive(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): bool => (bool) ($attributes['aktif'] ?? true),
            set: fn (bool $value): array => ['aktif' => $value],
        );
    }

    public function category(): BelongsTo
    {
        return $this->belongsTo(Category::class, 'kategori_id');
    }

    public function transactionItems(): HasMany
    {
        return $this->hasMany(TransactionItem::class, 'produk_id');
    }

    public function stockMovements(): HasMany
    {
        return $this->hasMany(StockMovement::class, 'produk_id');
    }
}
