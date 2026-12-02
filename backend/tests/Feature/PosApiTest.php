<?php

namespace Tests\Feature;

use App\Models\Category;
use App\Models\Product;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class PosApiTest extends TestCase
{
    use RefreshDatabase;

    private User $user;

    private Product $product;

    protected function setUp(): void
    {
        parent::setUp();
        $this->user = User::query()->create([
            'name' => 'Admin',
            'username' => 'admin',
            'password' => Hash::make('admin123'),
        ]);
        $category = Category::query()->create(['name' => 'Kopi']);
        $this->product = Product::query()->create([
            'category_id' => $category->id,
            'name' => 'Kopi Susu',
            'price' => 22000,
            'stock' => 10,
            'min_stock' => 2,
            'is_active' => true,
        ]);
    }

    public function test_domain_schema_uses_indonesian_tables_and_columns(): void
    {
        $this->assertTrue(Schema::hasTable('pengguna'));
        $this->assertTrue(Schema::hasTable('kategori'));
        $this->assertTrue(Schema::hasTable('produk'));
        $this->assertTrue(Schema::hasTable('transaksi'));
        $this->assertTrue(Schema::hasTable('detail_transaksi'));
        $this->assertTrue(Schema::hasTable('pergerakan_stok'));
        $this->assertTrue(Schema::hasTable('urutan_transaksi'));
        $this->assertFalse(Schema::hasTable('users'));
        $this->assertTrue(Schema::hasColumns('pengguna', ['nama', 'username', 'password']));
        $this->assertTrue(Schema::hasColumns('produk', [
            'kategori_id', 'nama', 'harga', 'path_gambar', 'stok', 'stok_minimum', 'aktif',
        ]));
        $this->assertTrue(Schema::hasColumns('transaksi', [
            'kode', 'pengguna_id', 'jenis_pesanan', 'nomor_meja', 'jenis_diskon',
            'nilai_diskon', 'jumlah_diskon', 'metode_bayar', 'uang_diterima',
            'kembalian', 'dibatalkan_pada', 'alasan_batal',
        ]));
        $this->assertTrue(Schema::hasColumns('detail_transaksi', [
            'transaksi_id', 'produk_id', 'nama_produk', 'harga', 'jumlah', 'catatan',
        ]));
        $this->assertTrue(Schema::hasColumns('pergerakan_stok', [
            'produk_id', 'jenis', 'jumlah', 'stok_setelah', 'referensi_id', 'alasan', 'pengguna_id',
        ]));
    }

    public function test_login_succeeds_and_returns_a_sanctum_token(): void
    {
        $response = $this->postJson('/api/login', [
            'username' => 'admin',
            'password' => 'admin123',
        ]);

        $response->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('data.user.username', 'admin')
            ->assertJsonStructure(['data' => ['token', 'user' => ['id', 'name', 'username']]]);
    }

    public function test_login_rejects_invalid_credentials(): void
    {
        $this->postJson('/api/login', ['username' => 'admin', 'password' => 'wrong'])
            ->assertUnauthorized()
            ->assertJsonPath('success', false)
            ->assertJsonStructure(['message', 'errors']);
    }

    public function test_logout_revokes_the_current_access_token(): void
    {
        $login = $this->postJson('/api/login', [
            'username' => 'admin',
            'password' => 'admin123',
        ])->assertOk();
        $headers = ['Authorization' => 'Bearer '.$login->json('data.token')];

        $this->getJson('/api/me', $headers)->assertOk();
        $this->postJson('/api/logout', [], $headers)->assertOk();
        $this->getJson('/api/me', $headers)->assertUnauthorized();
    }

    public function test_transaction_uses_server_prices_applies_discount_and_updates_stock(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $response = $this->postJson('/api/transactions', [
            'order_type' => 'dine_in',
            'table_number' => '5',
            'items' => [['product_id' => $this->product->id, 'quantity' => 2, 'note' => 'Less sugar']],
            'discount_type' => 'nominal',
            'discount_value' => 2000,
            'payment_method' => 'cash',
            'amount_paid' => 50000,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.subtotal', 44000)
            ->assertJsonPath('data.discount_amount', 2000)
            ->assertJsonPath('data.total', 42000)
            ->assertJsonPath('data.change_amount', 8000)
            ->assertJsonPath('data.items.0.product_name', 'Kopi Susu')
            ->assertJsonPath('data.items.0.price', 22000);
        $this->assertDatabaseHas('transaksi', [
            'kode' => $response->json('data.code'),
            'pengguna_id' => $this->user->id,
            'jenis_pesanan' => 'makan_di_tempat',
            'metode_bayar' => 'tunai',
            'status' => 'selesai',
        ]);
        $this->assertDatabaseHas('detail_transaksi', [
            'transaksi_id' => $response->json('data.id'),
            'produk_id' => $this->product->id,
            'nama_produk' => 'Kopi Susu',
            'harga' => 22000,
            'jumlah' => 2,
            'catatan' => 'Less sugar',
        ]);
        $this->assertDatabaseHas('produk', ['id' => $this->product->id, 'stok' => 8]);
        $this->assertDatabaseHas('pergerakan_stok', [
            'produk_id' => $this->product->id,
            'jenis' => 'penjualan',
            'jumlah' => -2,
            'stok_setelah' => 8,
        ]);
    }

    public function test_insufficient_stock_is_rejected_with_product_name(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $this->postJson('/api/transactions', [
            'order_type' => 'take_away',
            'items' => [['product_id' => $this->product->id, 'quantity' => 11]],
            'payment_method' => 'cash',
            'amount_paid' => 500000,
        ])->assertUnprocessable()
            ->assertJsonPath('success', false)
            ->assertJsonFragment(['Stok Kopi Susu tidak mencukupi.']);

        $this->assertDatabaseHas('produk', ['id' => $this->product->id, 'stok' => 10]);
    }

    public function test_cancelling_a_completed_transaction_returns_stock(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $created = $this->createSale(3);
        $transactionId = $created->json('data.id');

        $this->postJson("/api/transactions/{$transactionId}/cancel", [
            'cancel_reason' => 'Salah input',
        ])->assertOk()->assertJsonPath('data.status', 'cancelled');

        $this->assertDatabaseHas('produk', ['id' => $this->product->id, 'stok' => 10]);
        $this->assertDatabaseHas('transaksi', [
            'id' => $transactionId,
            'status' => 'dibatalkan',
            'alasan_batal' => 'Salah input',
        ]);
        $this->assertDatabaseHas('pergerakan_stok', [
            'produk_id' => $this->product->id,
            'jenis' => 'pembatalan',
            'jumlah' => 3,
            'stok_setelah' => 10,
        ]);
    }

    public function test_daily_report_excludes_cancelled_transactions(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $cancelled = $this->createSale(1);
        $this->postJson('/api/transactions/'.$cancelled->json('data.id').'/cancel', [
            'cancel_reason' => 'Batal',
        ])->assertOk();
        $this->createSale(2);

        $this->getJson('/api/reports/daily?date='.now()->toDateString())
            ->assertOk()
            ->assertJsonPath('data.revenue', 44000)
            ->assertJsonPath('data.transaction_count', 1)
            ->assertJsonPath('data.top_products.0.quantity', 2);
    }

    public function test_category_crud_rejects_deleting_a_used_category(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $created = $this->postJson('/api/categories', ['name' => 'Camilan'])
            ->assertCreated()
            ->json('data.id');

        $this->putJson("/api/categories/{$created}", ['name' => 'Snack'])
            ->assertOk()
            ->assertJsonPath('data.name', 'Snack');
        $this->deleteJson("/api/categories/{$created}")->assertOk();
        $this->deleteJson('/api/categories/'.$this->product->category_id)
            ->assertUnprocessable()
            ->assertJsonFragment(['Kategori masih digunakan oleh produk.']);
    }

    public function test_product_crud_uploads_a_public_image(): void
    {
        Storage::fake('public');
        $this->actingAs($this->user, 'sanctum');
        $this->getJson('/api/products/'.$this->product->id)
            ->assertOk()
            ->assertJsonPath('data.image_url', null);

        $id = $this->post('/api/products', [
            'category_id' => $this->product->category_id,
            'name' => 'Teh Lemon',
            'price' => 17000,
            'stock' => 5,
            'min_stock' => 2,
            'is_active' => 1,
            'image' => $this->sampleImage('lemon-tea.png'),
        ])->assertCreated()
            ->assertJsonPath('success', true)
            ->json('data.id');

        $this->assertDatabaseHas('produk', ['id' => $id, 'nama' => 'Teh Lemon']);
        $imagePath = Product::query()->findOrFail($id)->image_path;
        Storage::disk('public')->assertExists($imagePath);
        $this->assertSame(
            asset('storage/'.$imagePath),
            $this->getJson("/api/products/{$id}")->json('data.image_url'),
        );
        $this->post("/api/products/{$id}", [
            '_method' => 'PUT',
            'image' => $this->sampleImage('cappuccino.png'),
        ], ['Accept' => 'application/json'])->assertOk();
        Storage::disk('public')->assertMissing($imagePath);
        $imagePath = Product::query()->findOrFail($id)->image_path;
        Storage::disk('public')->assertExists($imagePath);
        $this->assertStringStartsWith('produk/', $imagePath);
        $this->post("/api/products/{$id}", [
            '_method' => 'PUT',
            'price' => 18000,
        ], ['Accept' => 'application/json'])
            ->assertOk()
            ->assertJsonPath('data.price', 18000);
        $this->deleteJson("/api/products/{$id}")->assertOk();
        $this->assertDatabaseMissing('produk', ['id' => $id]);
        Storage::disk('public')->assertMissing($imagePath);
    }

    public function test_deleting_a_product_without_history_removes_it_from_menu_and_stock_lists(): void
    {
        $this->actingAs($this->user, 'sanctum');

        $this->deleteJson("/api/products/{$this->product->id}")
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath('message', 'Produk berhasil dihapus.');

        $this->assertDatabaseMissing('produk', ['id' => $this->product->id]);
        $this->getJson('/api/products')
            ->assertOk()
            ->assertJsonMissing(['id' => $this->product->id]);
        $this->getJson('/api/stock')
            ->assertOk()
            ->assertJsonMissing(['id' => $this->product->id]);
    }

    public function test_deleting_a_product_with_history_deactivates_it_and_preserves_history(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $transactionId = $this->createSale(1)->assertCreated()->json('data.id');

        $this->deleteJson("/api/products/{$this->product->id}")
            ->assertOk()
            ->assertJsonPath('success', true)
            ->assertJsonPath(
                'message',
                'Menu sudah dipakai di transaksi atau pergerakan stok, sehingga dinonaktifkan dan riwayat tetap aman.',
            );

        $this->assertDatabaseHas('produk', ['id' => $this->product->id, 'aktif' => false]);
        $this->assertDatabaseHas('detail_transaksi', [
            'transaksi_id' => $transactionId,
            'produk_id' => $this->product->id,
            'nama_produk' => 'Kopi Susu',
        ]);
        $this->assertDatabaseHas('pergerakan_stok', ['produk_id' => $this->product->id]);

        $this->getJson('/api/products')
            ->assertOk()
            ->assertJsonMissing(['id' => $this->product->id]);
        $this->getJson('/api/stock')
            ->assertOk()
            ->assertJsonMissing(['id' => $this->product->id]);
        $this->getJson("/api/transactions/{$transactionId}")
            ->assertOk()
            ->assertJsonPath('data.items.0.product_name', 'Kopi Susu');
        $this->getJson('/api/reports/daily?date='.now()->toDateString())
            ->assertOk()
            ->assertJsonPath('data.revenue', 22000)
            ->assertJsonPath('data.top_products', []);
    }

    public function test_seeder_adds_example_images_to_all_twelve_menus(): void
    {
        Storage::fake('public');

        $this->seed(DatabaseSeeder::class);

        $products = Product::query()
            ->whereIn('nama', [
                'Kopi Susu Gula Aren',
                'Americano',
                'Cappuccino',
                'Kopi Tubruk',
                'Matcha Latte',
                'Chocolate',
                'Lemon Tea',
                'Teh Tarik',
                'Roti Bakar Cokelat',
                'Kentang Goreng',
                'Pisang Goreng',
                'Nasi Goreng',
            ])
            ->whereNotNull('image_path')
            ->get();
        $this->assertCount(12, $products);
        foreach ($products as $product) {
            Storage::disk('public')->assertExists($product->image_path);
        }
    }

    private function sampleImage(string $filename): UploadedFile
    {
        return new UploadedFile(
            database_path('seeders/product-images/'.$filename),
            $filename,
            'image/png',
            null,
            true,
        );
    }

    public function test_stock_adjustments_and_movements_are_recorded(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $this->postJson('/api/stock/in', [
            'product_id' => $this->product->id,
            'quantity' => 4,
            'reason' => 'Restock',
        ])->assertOk();
        $this->postJson('/api/stock/damaged', [
            'product_id' => $this->product->id,
            'quantity' => 2,
            'reason' => 'Kemasan rusak',
        ])->assertOk();

        $this->getJson('/api/stock/movements?product_id='.$this->product->id)
            ->assertOk()
            ->assertJsonPath('data.items.0.type', 'damaged')
            ->assertJsonPath('data.items.1.type', 'in');
        $this->getJson('/api/stock/movements?type=in')
            ->assertOk()
            ->assertJsonPath('data.items.0.type', 'in');
        $this->assertDatabaseHas('produk', ['id' => $this->product->id, 'stok' => 12]);
        $this->assertDatabaseHas('pergerakan_stok', [
            'produk_id' => $this->product->id,
            'jenis' => 'masuk',
            'jumlah' => 4,
        ]);
        $this->assertDatabaseHas('pergerakan_stok', [
            'produk_id' => $this->product->id,
            'jenis' => 'rusak',
            'jumlah' => -2,
        ]);
    }

    public function test_transaction_history_detail_and_sales_report_endpoints(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $created = $this->createSale(2)->assertCreated();
        $id = $created->json('data.id');

        $this->getJson('/api/transactions?status=completed')
            ->assertOk()
            ->assertJsonPath('data.items.0.id', $id);
        $this->getJson("/api/transactions/{$id}")
            ->assertOk()
            ->assertJsonPath('data.items.0.quantity', 2);
        $this->getJson('/api/reports/sales?range=weekly')
            ->assertOk()
            ->assertJsonPath('data.range', 'weekly');
    }

    public function test_report_and_transaction_numeric_values_are_serialized_as_integers(): void
    {
        $this->actingAs($this->user, 'sanctum');
        $created = $this->postJson('/api/transactions', [
            'order_type' => 'take_away',
            'items' => [['product_id' => $this->product->id, 'quantity' => 2]],
            'discount_type' => 'nominal',
            'discount_value' => 1000,
            'payment_method' => 'cash',
            'amount_paid' => 50000,
        ])->assertCreated();

        foreach ([
            'subtotal',
            'discount_value',
            'discount_amount',
            'total',
            'amount_paid',
            'change_amount',
        ] as $field) {
            $this->assertIsInt($created->json("data.{$field}"), "Transaction {$field} must be an integer.");
        }
        foreach (['price', 'quantity', 'subtotal'] as $field) {
            $this->assertIsInt($created->json("data.items.0.{$field}"), "Transaction item {$field} must be an integer.");
        }

        $daily = $this->getJson('/api/reports/daily?date='.now()->toDateString())->assertOk();
        $this->assertIsInt($daily->json('data.revenue'));
        $this->assertIsInt($daily->json('data.transaction_count'));
        $this->assertIsInt($daily->json('data.top_products.0.product_id'));
        $this->assertIsInt($daily->json('data.top_products.0.quantity'));

        $sales = $this->getJson('/api/reports/sales?range=weekly')->assertOk();
        $this->assertIsInt($sales->json('data.days.0.revenue'));
        $this->assertIsInt($sales->json('data.days.0.transaction_count'));
    }

    private function createSale(int $quantity)
    {
        return $this->postJson('/api/transactions', [
            'order_type' => 'take_away',
            'items' => [['product_id' => $this->product->id, 'quantity' => $quantity]],
            'payment_method' => 'cash',
            'amount_paid' => 500000,
        ]);
    }
}
