<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreCategoryRequest;
use App\Http\Requests\UpdateCategoryRequest;
use App\Http\Resources\CategoryResource;
use App\Models\Category;
use App\Support\ApiResponse;
use Illuminate\Validation\ValidationException;

class CategoryController extends Controller
{
    public function index(\Illuminate\Http\Request $request)
    {
        $categories = Category::query()->orderBy('nama')->get();
        return ApiResponse::success('Daftar kategori berhasil diambil.', CategoryResource::collection($categories)->resolve($request));
    }

    public function store(StoreCategoryRequest $request)
    {
        $category = Category::query()->create($request->validated());
        return ApiResponse::success('Kategori berhasil dibuat.', CategoryResource::make($category)->resolve($request), 201);
    }

    public function update(UpdateCategoryRequest $request, Category $category)
    {
        $category->update($request->validated());
        return ApiResponse::success('Kategori berhasil diperbarui.', CategoryResource::make($category->refresh())->resolve($request));
    }

    public function destroy(Category $category)
    {
        if ($category->products()->exists()) {
            throw ValidationException::withMessages([
                'category' => ['Kategori masih digunakan oleh produk.'],
            ]);
        }
        $category->delete();
        return ApiResponse::success('Kategori berhasil dihapus.');
    }
}
