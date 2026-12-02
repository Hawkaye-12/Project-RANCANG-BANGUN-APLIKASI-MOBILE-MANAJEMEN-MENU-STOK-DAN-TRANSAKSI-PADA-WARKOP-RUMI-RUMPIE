<?php

namespace App\Services;

use App\Models\Product;
use App\Models\StockMovement;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class StockService
{
    public function adjust(int $productId, int $quantity, string $type, ?string $reason, User $user): Product
    {
        return DB::transaction(function () use ($productId, $quantity, $type, $reason, $user): Product {
            $product = Product::query()->lockForUpdate()->findOrFail($productId);

            if ($type === 'damaged' && $quantity > $product->stock) {
                throw ValidationException::withMessages([
                    'quantity' => ["Jumlah barang rusak {$product->name} melebihi stok tersedia."],
                ]);
            }

            $product->stock += $type === 'in' ? $quantity : -$quantity;
            $product->save();
            StockMovement::query()->create([
                'product_id' => $product->id,
                'type' => $type,
                'quantity' => $type === 'in' ? $quantity : -$quantity,
                'stock_after' => $product->stock,
                'reason' => $reason,
                'user_id' => $user->id,
            ]);

            return $product->load('category');
        });
    }
}
