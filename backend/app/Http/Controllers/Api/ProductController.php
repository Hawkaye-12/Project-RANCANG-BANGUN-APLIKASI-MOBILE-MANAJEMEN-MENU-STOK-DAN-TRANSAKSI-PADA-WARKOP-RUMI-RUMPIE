<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreProductRequest;
use App\Http\Requests\UpdateProductRequest;
use App\Http\Resources\ProductResource;
use App\Models\Product;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;

class ProductController extends Controller
{
    public function index()
    {
        $query = Product::query()->with('category')->where('aktif', true)->orderBy('nama');
        if (request()->filled('category_id')) {
            $query->where('kategori_id', request()->integer('category_id'));
        }
        if (request()->filled('search')) {
            $search = request()->string('search')->toString();
            $query->where('nama', 'like', '%'.$search.'%');
        }
        $perPage = max(1, min(100, request()->integer('per_page', 20)));
        return ApiResponse::paginated('Daftar produk berhasil diambil.', $query->paginate($perPage), ProductResource::class, request());
    }

    public function store(StoreProductRequest $request)
    {
        $attributes = $request->safe()->except('image');
        if ($request->hasFile('image')) {
            $attributes['image_path'] = $request->file('image')->store('produk', 'public');
        }
        $product = Product::query()->create($attributes)->load('category');
        return ApiResponse::success('Produk berhasil dibuat.', ProductResource::make($product)->resolve($request), 201);
    }

    public function show(Product $product, Request $request)
    {
        return ApiResponse::success('Detail produk berhasil diambil.', ProductResource::make($product->load('category'))->resolve($request));
    }

    public function update(UpdateProductRequest $request, Product $product)
    {
        $attributes = $request->safe()->except('image');
        $oldImage = $product->image_path;
        if ($request->hasFile('image')) {
            $attributes['image_path'] = $request->file('image')->store('produk', 'public');
        }
        $product->update($attributes);
        if (isset($attributes['image_path']) && $oldImage) {
            Storage::disk('public')->delete($oldImage);
        }
        return ApiResponse::success('Produk berhasil diperbarui.', ProductResource::make($product->refresh()->load('category'))->resolve($request));
    }

    public function destroy(Product $product)
    {
        try {
            $hasHistory = DB::transaction(function () use ($product): bool {
                $product = Product::query()->lockForUpdate()->findOrFail($product->id);
                if ($product->transactionItems()->exists() || $product->stockMovements()->exists()) {
                    $product->update(['is_active' => false]);
                    return true;
                }

                $product->delete();
                return false;
            });
        } catch (QueryException) {
            return response()->json([
                'success' => false,
                'message' => 'Menu memiliki riwayat yang masih digunakan dan tidak dapat dihapus permanen.',
            ], 409);
        }

        if (!$hasHistory && $product->image_path) {
            Storage::disk('public')->delete($product->image_path);
        }

        return ApiResponse::success($hasHistory
            ? 'Menu sudah dipakai di transaksi atau pergerakan stok, sehingga dinonaktifkan dan riwayat tetap aman.'
            : 'Produk berhasil dihapus.');
    }
}
