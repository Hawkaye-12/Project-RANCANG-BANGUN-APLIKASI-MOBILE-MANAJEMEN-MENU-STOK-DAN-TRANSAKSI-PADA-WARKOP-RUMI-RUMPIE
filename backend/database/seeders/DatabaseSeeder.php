<?php

namespace Database\Seeders;

use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Storage;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        User::query()->updateOrCreate(['username' => 'admin'], [
            'name' => 'Administrator',
            'password' => 'admin123',
        ]);

        $products = [
            ['Kopi', 'Kopi Susu Gula Aren', 22000, 18, 5],
            ['Kopi', 'Americano', 18000, 14, 5],
            ['Kopi', 'Cappuccino', 25000, 11, 4],
            ['Kopi', 'Kopi Tubruk', 15000, 7, 4],
            ['Non-kopi', 'Matcha Latte', 26000, 9, 4],
            ['Non-kopi', 'Chocolate', 23000, 12, 4],
            ['Non-kopi', 'Lemon Tea', 17000, 3, 5],
            ['Non-kopi', 'Teh Tarik', 16000, 0, 5],
            ['Makanan', 'Roti Bakar Cokelat', 20000, 7, 3],
            ['Makanan', 'Kentang Goreng', 19000, 0, 4],
            ['Makanan', 'Pisang Goreng', 16000, 8, 3],
            ['Makanan', 'Nasi Goreng', 28000, 2, 5],
        ];

        foreach (array_unique(array_column($products, 0)) as $categoryName) {
            $category = Category::query()->updateOrCreate(
                ['nama' => $categoryName],
                ['name' => $categoryName],
            );
            foreach ($products as [$productCategory, $productName, $price, $stock, $minimum]) {
                if ($productCategory !== $categoryName) {
                    continue;
                }
                $product = Product::query()->updateOrCreate(['nama' => $productName], [
                    'name' => $productName,
                    'category_id' => $category->id,
                    'price' => $price,
                    'stock' => $stock,
                    'min_stock' => $minimum,
                    'is_active' => true,
                ]);
                if (!$product->image_path) {
                    $imageName = str($productName)->slug().'.png';
                    $imageFile = database_path('seeders/product-images/'.$imageName);
                    if (is_file($imageFile)) {
                        $imagePath = 'produk/'.$imageName;
                        Storage::disk('public')->put($imagePath, file_get_contents($imageFile));
                        $product->update(['image_path' => $imagePath]);
                    }
                }
            }
        }
    }
}
