<?php

namespace App\Services;

use App\Models\Product;
use App\Models\StockMovement;
use App\Models\Transaction;
use App\Models\TransactionItem;
use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class TransactionService
{
    public function create(array $data, User $user): Transaction
    {
        return DB::transaction(function () use ($data, $user): Transaction {
            $products = [];
            $quantities = [];
            foreach ($data['items'] as $item) {
                $productId = (int) $item['product_id'];
                $quantities[$productId] = ($quantities[$productId] ?? 0) + (int) $item['quantity'];
            }
            ksort($quantities);
            foreach (array_keys($quantities) as $productId) {
                $products[$productId] = Product::query()->lockForUpdate()->findOrFail($productId);
            }

            $subtotal = 0;
            foreach ($products as $productId => $product) {
                if (!$product->is_active) {
                    throw ValidationException::withMessages([
                        'items' => ["Produk {$product->name} tidak aktif."],
                    ]);
                }
                if ($quantities[$productId] > $product->stock) {
                    throw ValidationException::withMessages([
                        'items' => ["Stok {$product->name} tidak mencukupi."],
                    ]);
                }
                $subtotal += $product->price * $quantities[$productId];
            }

            $discountType = $data['discount_type'] ?? 'none';
            $discountValue = $discountType === 'none' ? 0 : (int) ($data['discount_value'] ?? 0);
            $discountAmount = match ($discountType) {
                'percent' => (int) floor($subtotal * $discountValue / 100),
                'nominal' => $discountValue,
                default => 0,
            };
            if ($discountAmount > $subtotal) {
                throw ValidationException::withMessages([
                    'discount_value' => ['Diskon nominal tidak boleh melebihi subtotal.'],
                ]);
            }

            $total = $subtotal - $discountAmount;
            $paymentMethod = $data['payment_method'];
            $amountPaid = $paymentMethod === 'qris' ? $total : (int) $data['amount_paid'];
            if ($amountPaid < $total) {
                throw ValidationException::withMessages([
                    'amount_paid' => ['Uang diterima kurang dari total tagihan.'],
                ]);
            }

            $now = now();
            $date = $now->toDateString();
            DB::table('urutan_transaksi')->insertOrIgnore([
                'sequence_date' => $date,
                'last_number' => 0,
            ]);
            $sequence = DB::table('urutan_transaksi')
                ->where('sequence_date', $date)
                ->lockForUpdate()
                ->first();
            $number = $sequence->last_number + 1;
            DB::table('urutan_transaksi')
                ->where('sequence_date', $date)
                ->update(['last_number' => $number]);

            $transaction = Transaction::query()->create([
                'code' => 'TRX-'.$now->format('Ymd').'-'.str_pad((string) $number, 4, '0', STR_PAD_LEFT),
                'user_id' => $user->id,
                'order_type' => $data['order_type'],
                'table_number' => $data['order_type'] === 'dine_in' ? ($data['table_number'] ?? null) : null,
                'subtotal' => $subtotal,
                'discount_type' => $discountType,
                'discount_value' => $discountValue,
                'discount_amount' => $discountAmount,
                'total' => $total,
                'payment_method' => $paymentMethod,
                'amount_paid' => $amountPaid,
                'change_amount' => $paymentMethod === 'cash' ? $amountPaid - $total : 0,
                'status' => 'completed',
            ]);

            foreach ($data['items'] as $item) {
                $product = $products[(int) $item['product_id']];
                $quantity = (int) $item['quantity'];
                TransactionItem::query()->create([
                    'transaction_id' => $transaction->id,
                    'product_id' => $product->id,
                    'product_name' => $product->name,
                    'price' => $product->price,
                    'quantity' => $quantity,
                    'note' => $item['note'] ?? null,
                    'subtotal' => $product->price * $quantity,
                ]);
            }

            foreach ($products as $productId => $product) {
                $quantity = $quantities[$productId];
                $product->stock -= $quantity;
                $product->save();
                StockMovement::query()->create([
                    'product_id' => $product->id,
                    'type' => 'sale',
                    'quantity' => -$quantity,
                    'stock_after' => $product->stock,
                    'reference_id' => $transaction->id,
                    'reason' => $transaction->code,
                    'user_id' => $user->id,
                ]);
            }

            return $transaction->load('items');
        });
    }

    public function cancel(Transaction $transaction, string $reason, User $user): Transaction
    {
        return DB::transaction(function () use ($transaction, $reason, $user): Transaction {
            $transaction = Transaction::query()
                ->whereKey($transaction->id)
                ->lockForUpdate()
                ->with('items')
                ->firstOrFail();
            if ($transaction->status !== 'completed') {
                throw ValidationException::withMessages([
                    'transaction' => ['Hanya transaksi completed yang dapat dibatalkan.'],
                ]);
            }

            $quantities = [];
            foreach ($transaction->items as $item) {
                $quantities[$item->product_id] = ($quantities[$item->product_id] ?? 0) + $item->quantity;
            }
            ksort($quantities);
            foreach ($quantities as $productId => $quantity) {
                $product = Product::query()->lockForUpdate()->findOrFail($productId);
                $product->stock += $quantity;
                $product->save();
                StockMovement::query()->create([
                    'product_id' => $product->id,
                    'type' => 'cancel_return',
                    'quantity' => $quantity,
                    'stock_after' => $product->stock,
                    'reference_id' => $transaction->id,
                    'reason' => $reason,
                    'user_id' => $user->id,
                ]);
            }

            $transaction->update([
                'status' => 'cancelled',
                'cancelled_at' => now(),
                'cancel_reason' => $reason,
            ]);

            return $transaction->load('items');
        });
    }
}
