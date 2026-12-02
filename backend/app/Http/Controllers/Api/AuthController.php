<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\LoginRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Support\ApiResponse;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    public function login(LoginRequest $request)
    {
        $user = User::query()->where('username', $request->validated('username'))->first();
        if (!$user || !Hash::check($request->validated('password'), $user->password)) {
            return response()->json([
                'success' => false,
                'message' => 'Username atau password salah.',
                'errors' => ['credentials' => ['Username atau password salah.']],
            ], 401);
        }

        $token = $user->createToken('flutter-pos')->plainTextToken;
        return ApiResponse::success('Login berhasil.', [
            'token' => $token,
            'user' => UserResource::make($user)->resolve($request),
        ]);
    }

    public function logout(\Illuminate\Http\Request $request)
    {
        $request->user()->currentAccessToken()->delete();
        Auth::forgetGuards();
        return ApiResponse::success('Logout berhasil.');
    }

    public function me(\Illuminate\Http\Request $request)
    {
        return ApiResponse::success('Data pengguna berhasil diambil.', UserResource::make($request->user())->resolve($request));
    }
}
