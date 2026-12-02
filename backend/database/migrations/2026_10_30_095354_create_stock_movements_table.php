<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('pergerakan_stok', function (Blueprint $table) {
            $table->id();
            $table->foreignId('produk_id')->constrained('produk')->restrictOnDelete();
            $table->enum('jenis', ['masuk', 'penjualan', 'rusak', 'pembatalan']);
            $table->integer('jumlah');
            $table->unsignedInteger('stok_setelah');
            $table->unsignedBigInteger('referensi_id')->nullable();
            $table->text('alasan')->nullable();
            $table->foreignId('pengguna_id')->constrained('pengguna')->restrictOnDelete();
            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('pergerakan_stok');
    }
};
