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
        Schema::create('transaksi', function (Blueprint $table) {
            $table->id();
            $table->string('kode')->unique();
            $table->foreignId('pengguna_id')->constrained('pengguna')->restrictOnDelete();
            $table->enum('jenis_pesanan', ['makan_di_tempat', 'bawa_pulang']);
            $table->string('nomor_meja')->nullable();
            $table->unsignedBigInteger('subtotal');
            $table->enum('jenis_diskon', ['none', 'nominal', 'percent']);
            $table->unsignedBigInteger('nilai_diskon')->default(0);
            $table->unsignedBigInteger('jumlah_diskon')->default(0);
            $table->unsignedBigInteger('total');
            $table->enum('metode_bayar', ['tunai', 'qris']);
            $table->unsignedBigInteger('uang_diterima');
            $table->unsignedBigInteger('kembalian')->default(0);
            $table->enum('status', ['selesai', 'dibatalkan'])->default('selesai');
            $table->timestamp('dibatalkan_pada')->nullable();
            $table->text('alasan_batal')->nullable();
            $table->timestamps();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('transaksi');
    }
};
