<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\DamagedStockRequest;
use App\Http\Requests\StockAdjustmentRequest;
use App\Http\Resources\ProductResource;
use App\Http\Resources\StockMovementResource;
use App\Models\Product;
use App\Models\StockMovement;
use App\Services\StockService;
use App\Support\ApiResponse;
use Illuminate\Http\Request;

class StockController extends Controller
{
    public function index()
    {
        $query = Product::query()->with('category')->where('aktif', true)->orderBy('nama');
        $perPage = max(1, min(100, request()->integer('per_page', 20)));
        return ApiResponse::paginated('Daftar stok berhasil diambil.', $query->paginate($perPage), ProductResource::class, request());
    }

    public function incoming(StockAdjustmentRequest $request, StockService $service)
    {
        $data = $request->validated();
        $product = $service->adjust($data['product_id'], $data['quantity'], 'in', $data['reason'] ?? null, $request->user());
        return ApiResponse::success('Stok berhasil ditambahkan.', ProductResource::make($product)->resolve($request));
    }

    public function damaged(DamagedStockRequest $request, StockService $service)
    {
        $data = $request->validated();
        $product = $service->adjust($data['product_id'], $data['quantity'], 'damaged', $data['reason'], $request->user());
        return ApiResponse::success('Stok rusak berhasil dicatat.', ProductResource::make($product)->resolve($request));
    }

    public function movements(Request $request)
    {
        $request->validate([
            'date_from' => ['sometimes', 'date_format:Y-m-d'],
            'date_to' => ['sometimes', 'date_format:Y-m-d', 'after_or_equal:date_from'],
            'type' => ['sometimes', 'in:in,sale,damaged,cancel_return'],
            'product_id' => ['sometimes', 'integer', 'exists:produk,id'],
        ]);
        $query = StockMovement::query()->with('product')->orderByDesc('id');
        if ($request->filled('product_id')) {
            $query->where('produk_id', $request->integer('product_id'));
        }
        if ($request->filled('type')) {
            $query->where('jenis', StockMovement::databaseType($request->query('type')));
        }
        if ($request->filled('date_from')) {
            $query->whereDate('created_at', '>=', $request->query('date_from'));
        }
        if ($request->filled('date_to')) {
            $query->whereDate('created_at', '<=', $request->query('date_to'));
        }
        $perPage = max(1, min(100, $request->integer('per_page', 20)));
        return ApiResponse::paginated('Riwayat pergerakan stok berhasil diambil.', $query->paginate($perPage), StockMovementResource::class, $request);
    }
}
