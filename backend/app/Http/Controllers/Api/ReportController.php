<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Transaction;
use App\Support\ApiResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class ReportController extends Controller
{
    public function daily(Request $request)
    {
        $date = $request->validate([
            'date' => ['sometimes', 'date_format:Y-m-d'],
        ])['date'] ?? now()->toDateString();
        $transactions = Transaction::query()
            ->where('status', Transaction::databaseStatus('completed'))
            ->whereDate('created_at', $date);
        $topProducts = DB::table('detail_transaksi')
            ->join('transaksi', 'transaksi.id', '=', 'detail_transaksi.transaksi_id')
            ->join('produk', 'produk.id', '=', 'detail_transaksi.produk_id')
            ->where('produk.aktif', true)
            ->where('transaksi.status', Transaction::databaseStatus('completed'))
            ->whereDate('transaksi.created_at', $date)
            ->select('detail_transaksi.produk_id as product_id', 'detail_transaksi.nama_produk as product_name')
            ->selectRaw('SUM(detail_transaksi.jumlah) as quantity')
            ->groupBy('detail_transaksi.produk_id', 'detail_transaksi.nama_produk')
            ->orderByDesc('quantity')
            ->limit(5)
            ->get()
            ->map(fn (object $product): array => [
                'product_id' => (int) $product->product_id,
                'product_name' => $product->product_name,
                'quantity' => (int) $product->quantity,
            ]);

        return ApiResponse::success('Laporan harian berhasil diambil.', [
            'date' => $date,
            'revenue' => (int) (clone $transactions)->sum('total'),
            'transaction_count' => (int) (clone $transactions)->count(),
            'top_products' => $topProducts,
        ]);
    }

    public function sales(Request $request)
    {
        $validated = $request->validate(['range' => ['required', 'in:weekly,monthly']]);
        $end = now()->toDateString();
        $start = now()->subDays($validated['range'] === 'weekly' ? 6 : 29)->toDateString();
        $rows = Transaction::query()
            ->where('status', Transaction::databaseStatus('completed'))
            ->whereBetween(DB::raw('DATE(created_at)'), [$start, $end])
            ->selectRaw('DATE(created_at) as date, SUM(total) as revenue, COUNT(*) as transaction_count')
            ->groupBy(DB::raw('DATE(created_at)'))
            ->orderBy('date')
            ->get()
            ->map(fn (object $row): array => [
                'date' => $row->date,
                'revenue' => (int) $row->revenue,
                'transaction_count' => (int) $row->transaction_count,
            ]);

        return ApiResponse::success('Laporan penjualan berhasil diambil.', [
            'range' => $validated['range'],
            'date_from' => $start,
            'date_to' => $end,
            'days' => $rows,
        ]);
    }
}
