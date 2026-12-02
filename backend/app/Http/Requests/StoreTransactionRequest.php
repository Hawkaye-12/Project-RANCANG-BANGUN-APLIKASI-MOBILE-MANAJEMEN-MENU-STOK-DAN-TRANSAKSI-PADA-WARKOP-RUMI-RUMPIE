<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreTransactionRequest extends FormRequest
{
    /**
     * Determine if the user is authorized to make this request.
     */
    public function authorize(): bool { return true; }

    /**
     * Get the validation rules that apply to the request.
     *
     */
    public function rules(): array
    {
        return [
            'order_type' => ['required', 'in:dine_in,take_away'],
            'table_number' => ['nullable', 'string', 'max:30', 'required_if:order_type,dine_in'],
            'items' => ['required', 'array', 'min:1'],
            'items.*.product_id' => ['required', 'integer', 'exists:produk,id'],
            'items.*.quantity' => ['required', 'integer', 'min:1'],
            'items.*.note' => ['nullable', 'string', 'max:1000'],
            'discount_type' => ['sometimes', 'in:none,nominal,percent'],
            'discount_value' => ['sometimes', 'integer', 'min:0'],
            'payment_method' => ['required', 'in:cash,qris'],
            'amount_paid' => ['required_if:payment_method,cash', 'nullable', 'integer', 'min:0'],
        ];

    }

    public function withValidator($validator): void
    {
        $validator->sometimes('discount_value', 'max:100', fn ($input) => ($input->discount_type ?? 'none') === 'percent');
    }
}
