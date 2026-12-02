<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Casts\Attribute;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Category extends Model
{
    use HasFactory;

    protected $table = 'kategori';

    protected $fillable = ['name'];

    protected function name(): Attribute
    {
        return Attribute::make(
            get: fn (mixed $value, array $attributes): ?string => $attributes['nama'] ?? null,
            set: fn (string $value): array => ['nama' => $value],
        );
    }

    public function products(): HasMany
    {
        return $this->hasMany(Product::class, 'kategori_id');
    }
}
