<?php

namespace App\Http\Resources;

use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

class ProductResource extends JsonResource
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
            'category_id' => $this->category_id,
            'category' => CategoryResource::make($this->whenLoaded('category')),
            'name' => $this->name,
            'price' => (int) $this->price,
            'image_url' => $this->image_path
                ? asset('storage/'.ltrim($this->image_path, '/'))
                : null,
            'stock' => (int) $this->stock,
            'min_stock' => (int) $this->min_stock,
            'is_active' => $this->is_active,
            'stock_status' => $this->stock === 0
                ? 'habis'
                : ($this->stock <= $this->min_stock ? 'menipis' : 'aman'),
            'created_at' => $this->created_at?->toISOString(),
            'updated_at' => $this->updated_at?->toISOString(),
        ];
    }
}
