<?php

use Illuminate\Http\Request;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\CategoryController;
use App\Http\Controllers\Api\ProductController;
use App\Http\Controllers\Api\ReportController;
use App\Http\Controllers\Api\StockController;
use App\Http\Controllers\Api\TransactionController;
use Illuminate\Support\Facades\Route;

Route::post('/login', [AuthController::class, 'login']);

Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);

    Route::apiResource('categories', CategoryController::class)->except(['show']);
    Route::apiResource('products', ProductController::class);

    Route::get('/stock', [StockController::class, 'index']);
    Route::post('/stock/in', [StockController::class, 'incoming']);
    Route::post('/stock/damaged', [StockController::class, 'damaged']);
    Route::get('/stock/movements', [StockController::class, 'movements']);

    Route::get('/transactions', [TransactionController::class, 'index']);
    Route::post('/transactions', [TransactionController::class, 'store']);
    Route::get('/transactions/{transaction}', [TransactionController::class, 'show']);
    Route::post('/transactions/{transaction}/cancel', [TransactionController::class, 'cancel']);

    Route::get('/reports/daily', [ReportController::class, 'daily']);
    Route::get('/reports/sales', [ReportController::class, 'sales']);
});
