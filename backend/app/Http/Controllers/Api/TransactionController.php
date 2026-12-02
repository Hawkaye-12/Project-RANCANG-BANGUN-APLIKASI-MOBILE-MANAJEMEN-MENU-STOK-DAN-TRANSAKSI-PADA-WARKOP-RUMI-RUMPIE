<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\CancelTransactionRequest;
use App\Http\Requests\StoreTransactionRequest;
use App\Http\Resources\TransactionResource;
use App\Models\Transaction;
use App\Services\TransactionService;
use App\Support\ApiResponse;
use Illuminate\Http\Request;

class TransactionController extends Controller
{
    public function index(Request $request)
    {
        $query = Transaction::query()->with('items')->latest();
        if ($request->filled('date_from')) {
            $query->whereDate('created_at', '>=', $request->query('date_from'));
        }
        if ($request->filled('date_to')) {
            $query->whereDate('created_at', '<=', $request->query('date_to'));
        }
        if ($request->filled('status')) {
            $query->where('status', Transaction::databaseStatus($request->query('status')));
        }
        $perPage = max(1, min(100, $request->integer('per_page', 20)));
        return ApiResponse::paginated('Daftar transaksi berhasil diambil.', $query->paginate($perPage), TransactionResource::class, $request);
    }

    public function store(StoreTransactionRequest $request, TransactionService $service)
    {
        $transaction = $service->create($request->validated(), $request->user());
        return ApiResponse::success('Transaksi berhasil disimpan.', TransactionResource::make($transaction)->resolve($request), 201);
    }

    public function show(Transaction $transaction, Request $request)
    {
        return ApiResponse::success('Detail transaksi berhasil diambil.', TransactionResource::make($transaction->load('items'))->resolve($request));
    }

    public function cancel(CancelTransactionRequest $request, Transaction $transaction, TransactionService $service)
    {
        $transaction = $service->cancel($transaction, $request->validated('cancel_reason'), $request->user());
        return ApiResponse::success('Transaksi berhasil dibatalkan dan stok dikembalikan.', TransactionResource::make($transaction)->resolve($request));
    }
}
