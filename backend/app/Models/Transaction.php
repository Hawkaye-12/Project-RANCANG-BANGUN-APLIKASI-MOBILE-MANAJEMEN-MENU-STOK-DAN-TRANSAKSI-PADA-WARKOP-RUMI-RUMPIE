<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Transaction extends Model
{
    use HasFactory;

    protected $table = 'transaksi';

    protected $fillable = [
        'code',
        'user_id',
        'order_type',
        'table_number',
        'subtotal',
        'discount_type',
        'discount_value',
        'discount_amount',
        'total',
        'payment_method',
        'amount_paid',
        'change_amount',
        'status',
        'cancelled_at',
        'cancel_reason',
    ];

    protected function casts(): array
    {
        return [
            'subtotal' => 'integer',
            'discount_value' => 'integer',
            'discount_amount' => 'integer',
            'total' => 'integer',
            'amount_paid' => 'integer',
            'change_amount' => 'integer',
            'dibatalkan_pada' => 'datetime',
        ];
    }

    protected function code(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['kode'] ?? null,
            set: fn (string $value): array => ['kode' => $value],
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

    protected function orderType(): Attribute
    {
        // Nilai lokal diterjemahkan agar kontrak API tetap berbahasa Inggris.
        return Attribute::make(
            get: fn (mixed $value, array $attributes): string => self::apiOrderType($attributes['jenis_pesanan']),
            set: fn (string $value): array => ['jenis_pesanan' => self::databaseOrderType($value)],
        );
    }

    protected function tableNumber(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['nomor_meja'] ?? null,
            set: fn (?string $value): array => ['nomor_meja' => $value],
        );
    }

    protected function discountType(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): string => $attributes['jenis_diskon'],
            set: fn (string $value): array => ['jenis_diskon' => $value],
        );
    }

    protected function discountValue(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['nilai_diskon'] ?? 0),
            set: fn (int $value): array => ['nilai_diskon' => $value],
        );
    }

    protected function discountAmount(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['jumlah_diskon'] ?? 0),
            set: fn (int $value): array => ['jumlah_diskon' => $value],
        );
    }

    protected function paymentMethod(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): string => self::apiPaymentMethod($attributes['metode_bayar']),
            set: fn (string $value): array => ['metode_bayar' => self::databasePaymentMethod($value)],
        );
    }

    protected function amountPaid(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['uang_diterima'] ?? 0),
            set: fn (int $value): array => ['uang_diterima' => $value],
        );
    }

    protected function changeAmount(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): int => (int) ($attributes['kembalian'] ?? 0),
            set: fn (int $value): array => ['kembalian' => $value],
        );
    }

    protected function status(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): string => self::apiStatus($value),
            set: fn (string $value): array => ['status' => self::databaseStatus($value)],
        );
    }

    protected function cancelledAt(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes) => isset($attributes['dibatalkan_pada'])
                ? $this->asDateTime($attributes['dibatalkan_pada'])
                : null,
            set: fn (mixed $value): array => ['dibatalkan_pada' => $value],
        );
    }

    protected function cancelReason(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['alasan_batal'] ?? null,
            set: fn (?string $value): array => ['alasan_batal' => $value],
        );
    }

    public static function databaseStatus(string $status): string
    {
        return match ($status) {
            'completed' => 'selesai',
            'cancelled' => 'dibatalkan',
            default => $status,
        };
    }

    private static function apiStatus(string $status): string
    {
        return match ($status) {
            'selesai' => 'completed',
            'dibatalkan' => 'cancelled',
            default => $status,
        };
    }

    private static function databaseOrderType(string $type): string
    {
        return match ($type) {
            'dine_in' => 'makan_di_tempat',
            'take_away' => 'bawa_pulang',
            default => $type,
        };
    }

    private static function apiOrderType(string $type): string
    {
        return match ($type) {
            'makan_di_tempat' => 'dine_in',
            'bawa_pulang' => 'take_away',
            default => $type,
        };
    }

    private static function databasePaymentMethod(string $method): string
    {
        return $method === 'cash' ? 'tunai' : $method;
    }

    private static function apiPaymentMethod(string $method): string
    {
        return $method === 'tunai' ? 'cash' : $method;
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class, 'pengguna_id');
    }

    public function items(): HasMany
    {
        return $this->hasMany(TransactionItem::class, 'transaksi_id');
    }
}
