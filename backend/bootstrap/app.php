<?php

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Validation\ValidationException;
use Symfony\Component\HttpKernel\Exception\HttpExceptionInterface;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        //
    })
    ->withExceptions(function (Exceptions $exceptions) {
        $exceptions->render(function (ValidationException $exception, Request $request) {
            if (!$request->is('api/*')) {
                return null;
            }
            return response()->json([
                'success' => false,
                'message' => collect($exception->errors())->flatten()->first() ?: 'Data yang diberikan tidak valid.',
                'errors' => $exception->errors(),
            ], 422);
        });
        $exceptions->render(function (AuthenticationException $exception, Request $request) {
            if (!$request->is('api/*')) {
                return null;
            }
            return response()->json([
                'success' => false,
                'message' => 'Unauthenticated.',
                'errors' => ['authentication' => ['Token tidak ada atau tidak valid.']],
            ], 401);
        });
        $exceptions->render(function (HttpExceptionInterface $exception, Request $request) {
            if (!$request->is('api/*')) {
                return null;
            }
            $status = $exception->getStatusCode();
            return response()->json([
                'success' => false,
                'message' => $status === 404 ? 'Data atau endpoint tidak ditemukan.' : 'Permintaan tidak dapat diproses.',
                'errors' => ['request' => [$status === 404 ? 'Resource tidak ditemukan.' : 'HTTP '.$status]],
            ], $status);
        });
        $exceptions->render(function (\Throwable $exception, Request $request) {
            if (!$request->is('api/*')) {
                return null;
            }
            return response()->json([
                'success' => false,
                'message' => 'Terjadi kesalahan internal.',
                'errors' => ['server' => ['Silakan coba kembali atau hubungi administrator.']],
            ], 500);
        });
    })->create();
