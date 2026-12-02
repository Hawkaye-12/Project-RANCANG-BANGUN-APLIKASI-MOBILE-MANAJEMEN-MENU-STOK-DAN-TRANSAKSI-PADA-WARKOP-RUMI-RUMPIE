<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class TransactionResource extends JsonResource
{
    /**
     * Transform the resource into an array.
     *
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'code' => $this->code,
            'user_id' => $this->user_id,
            'order_type' => $this->order_type,
            'table_number' => $this->table_number,
            'subtotal' => (int) $this->subtotal,
            'discount_type' => $this->discount_type,
            'discount_value' => (int) $this->discount_value,
            'discount_amount' => (int) $this->discount_amount,
            'total' => (int) $this->total,
            'payment_method' => $this->payment_method,
            'amount_paid' => (int) $this->amount_paid,
            'change_amount' => (int) $this->change_amount,
            'status' => $this->status,
            'cancelled_at' => $this->cancelled_at?->toISOString(),
            'cancel_reason' => $this->cancel_reason,
            'items' => TransactionItemResource::collection($this->whenLoaded('items')),
            'created_at' => $this->created_at?->toISOString(),
        ];
    }
}
