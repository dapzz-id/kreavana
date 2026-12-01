<?php

namespace App\Http\Controllers;

use App\Models\User;
use App\Models\UserCredential;
use App\Models\UserDevice;
use App\Services\TokenService;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;
use Tymon\JWTAuth\Facades\JWTAuth;

class AuthController
{
    protected TokenService $tokenService;

    public function __construct(TokenService $tokenService)
    {
        $this->tokenService = $tokenService;
    }

    /**
     * Universal Registration.
     */
    public function register(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'username' => 'required|string|alpha_dash|min:3|max:50|unique:users,username',
            'email' => 'required|string|email|max:255|unique:users,email',
            'password' => 'required|string|min:8',
            'full_name' => 'required|string|max:255',
            'phone' => 'nullable|string|max:30|unique:users,phone',
            'device_id' => 'nullable|string',
            'device_name' => 'nullable|string',
            'platform' => 'nullable|string|in:ios,android,web,windows,macos,linux',
        ], [
            'username.required' => 'Username wajib diisi.',
            'username.unique' => 'Username ini sudah digunakan. Silakan pilih username lain.',
            'username.alpha_dash' => 'Username hanya boleh berisi huruf, angka, tanda hubung (-), dan garis bawah (_).',
            'username.min' => 'Username minimal 3 karakter.',
            'email.required' => 'Alamat email wajib diisi.',
            'email.email' => 'Format email tidak valid.',
            'email.unique' => 'Alamat email ini sudah terdaftar. Silakan gunakan email lain atau masuk ke akun Anda.',
            'password.required' => 'Kata sandi wajib diisi.',
            'password.min' => 'Kata sandi minimal 8 karakter.',
            'full_name.required' => 'Nama lengkap wajib diisi.',
            'phone.unique' => 'Nomor telepon ini sudah digunakan.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => 'Validasi pendaftaran gagal.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $clientId = $request->get('resolved_client_id', 'kreavana_app');

        // Create User
        $user = User::create([
            'username' => strtolower($request->username),
            'email' => strtolower($request->email),
            'phone' => $request->phone,
            'full_name' => $request->full_name,
            'display_name' => $request->display_name ?? $request->full_name,
            'locale' => $request->locale ?? 'id',
            'timezone' => $request->timezone ?? 'Asia/Jakarta',
            'last_login_at' => now(),
        ]);

        // Create Credential
        UserCredential::create([
            'user_id' => $user->id,
            'password_hash' => Hash::make($request->password),
            'is_email_verified' => false,
            'password_changed_at' => now(),
        ]);

        // Register Device if provided
        if ($request->device_id) {
            UserDevice::updateOrCreate(
                ['user_id' => $user->id, 'device_id' => $request->device_id],
                [
                    'device_name' => $request->device_name,
                    'platform' => $request->platform ?? 'web',
                    'last_active_at' => now(),
                ]
            );
        }

        // Issue tokens
        $tokens = $this->tokenService->createTokensForUser(
            $user,
            $clientId,
            $request->device_id,
            $request->ip(),
            $request->userAgent()
        );

        return response()->json([
            'status' => true,
            'message' => 'Registrasi identitas universal berhasil.',
            'data' => [
                'user' => [
                    'id' => $user->id,
                    'username' => $user->username,
                    'email' => $user->email,
                    'phone' => $user->phone,
                    'full_name' => $user->full_name,
                    'avatar_url' => $user->avatar_url,
                    'is_email_verified' => false,
                ],
                'tokens' => $tokens,
            ],
        ], 201);
    }

    /**
     * Universal Login.
     */
    public function login(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'identifier' => 'required_without:email|string',
            'email' => 'required_without:identifier|string',
            'password' => 'required|string',
            'device_id' => 'nullable|string',
            'device_name' => 'nullable|string',
            'platform' => 'nullable|string|in:ios,android,web,windows,macos,linux',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => 'Parameter login tidak lengkap.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $rawIdentifier = trim((string) ($request->input('identifier') ?? $request->input('email')));
        $identifier = strtolower($rawIdentifier);
        $clientId = $request->get('resolved_client_id', 'kreavana_app');

        // Find user by email, username, or phone
        $user = User::whereRaw('LOWER(email) = ?', [$identifier])
            ->orWhereRaw('LOWER(username) = ?', [$identifier])
            ->when($rawIdentifier !== '', fn ($q) => $q->orWhere('phone', $rawIdentifier))
            ->first();

        if (!$user) {
            return response()->json([
                'status' => false,
                'message' => 'Kredensial tidak valid.',
            ], 401);
        }

        if (!$user->is_active || $user->is_suspended) {
            return response()->json([
                'status' => false,
                'message' => 'Akun dinonaktifkan atau ditangguhkan.',
            ], 403);
        }

        $credential = $user->credential;
        if (!$credential || !Hash::check($request->password, $credential->password_hash)) {
            // Increment failed attempts
            if ($credential) {
                $credential->increment('failed_login_attempts');
            }
            return response()->json([
                'status' => false,
                'message' => 'Kredensial tidak valid.',
            ], 401);
        }

        if (!$credential->is_email_verified) {
            return response()->json([
                'status' => false,
                'message' => 'Email Anda belum diverifikasi.',
                'error_code' => 'email_not_verified',
                'data' => [
                    'email' => $user->email,
                    'user' => [
                        'id' => $user->id,
                        'username' => $user->username,
                        'email' => $user->email,
                        'phone' => $user->phone,
                        'full_name' => $user->full_name,
                        'display_name' => $user->display_name,
                        'avatar_url' => $user->avatar_url,
                        'is_email_verified' => false,
                    ],
                ],
            ], 403);
        }

        // Reset failed login attempts
        $credential->update(['failed_login_attempts' => 0]);

        // Enforce 2FA / MFA Challenge if enabled on UserCredential (Zero premature JWT issuance!)
        if ($credential->two_factor_enabled && !empty($credential->two_factor_secret)) {
            if ($credential->mfa_locked_until && $credential->mfa_locked_until->isFuture()) {
                return response()->json([
                    'status' => false,
                    'message' => 'Verifikasi 2FA dikunci sementara karena terlalu banyak percobaan gagal. Silakan coba lagi nanti.',
                    'error_code' => 'mfa_temporarily_locked',
                ], 429);
            }

            return $this->issueMfaChallengeResponse($user, $clientId, 'password', $request);
        }

        $user->update(['last_login_at' => now()]);

        // Register Device
        if ($request->device_id) {
            UserDevice::updateOrCreate(
                ['user_id' => $user->id, 'device_id' => $request->device_id],
                [
                    'device_name' => $request->device_name,
                    'platform' => $request->platform ?? 'web',
                    'last_active_at' => now(),
                ]
            );
        }

        // Issue tokens
        $tokens = $this->tokenService->createTokensForUser(
            $user,
            $clientId,
            $request->device_id,
            $request->ip(),
            $request->userAgent()
        );

        return response()->json([
            'status' => true,
            'message' => 'Login identitas universal berhasil.',
            'data' => [
                'user' => [
                    'id' => $user->id,
                    'username' => $user->username,
                    'email' => $user->email,
                    'phone' => $user->phone,
                    'full_name' => $user->full_name,
                    'display_name' => $user->display_name,
                    'avatar_url' => $user->avatar_url,
                    'is_email_verified' => true,
                    'is_kyc_verified' => $user->kyc?->status === 'approved',
                    'two_factor_enabled' => false,
                ],
                'tokens' => $tokens,
            ],
        ]);
    }

    /**
     * Refresh Token (Session Continuity without logout).
     */
    public function refresh(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'refresh_token' => 'required|string',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => 'Refresh token diperlukan.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $clientId = $request->get('resolved_client_id', 'kreavana_app');

        $tokens = $this->tokenService->refreshSession(
            $request->refresh_token,
            $clientId,
            $request->ip()
        );

        if (!$tokens) {
            return response()->json([
                'status' => false,
                'message' => 'Sesi tidak valid atau telah kedaluwarsa. Silakan login kembali.',
            ], 401);
        }

        return response()->json([
            'status' => true,
            'message' => 'Token berhasil diperbarui.',
            'data' => $tokens,
        ]);
    }

    /**
     * Get Current Authenticated User (Profile & KYC Status).
     */
    public function me(Request $request)
    {
        $user = JWTAuth::parseToken()->authenticate();
        $user->load(['kyc', 'addresses']);

        return response()->json([
            'status' => true,
            'data' => [
                'id' => $user->id,
                'username' => $user->username,
                'email' => $user->email,
                'phone' => $user->phone,
                'full_name' => $user->full_name,
                'display_name' => $user->display_name,
                'avatar_url' => $user->avatar_url,
                'locale' => $user->locale,
                'timezone' => $user->timezone,
                'two_factor_enabled' => (bool) ($user->credential?->two_factor_enabled),
                'kyc' => $user->kyc ? [
                    'status' => $user->kyc->status,
                    'verification_type' => $user->kyc->verification_type,
                    'verified_at' => $user->kyc->verified_at,
                ] : null,
                'addresses' => $user->addresses,
            ],
        ]);
    }

    /**
     * Local Logout (Revoke only current session).
     */
    public function logout(Request $request)
    {
        $payload = JWTAuth::parseToken()->getPayload();
        $sessionId = $payload->get('session_id');
        $userId = $payload->get('sub');

        if ($sessionId && $userId) {
            $this->tokenService->revokeSession($sessionId, $userId);
        }

        return response()->json([
            'status' => true,
            'message' => 'Berhasil logout dari sesi ini.',
        ]);
    }

    /**
     * Global Logout (Revoke ALL sessions across ALL apps and devices).
     */
    public function logoutAllDevices(Request $request)
    {
        $userId = JWTAuth::parseToken()->getPayload()->get('sub');

        $count = $this->tokenService->revokeAllSessionsForUser($userId);

        $user = User::find($userId);
        \App\Services\BackchannelService::notifySessionRevocation($userId, $user?->email, 'logout_all_devices');

        return response()->json([
            'status' => true,
            'message' => "Berhasil logout dari semua perangkat ($count sesi dicabut).",
        ]);
    }

    /**
     * Universal Social Login (Google & Federated Providers).
     */
    public function socialLogin(Request $request)
    {
        $validator = Validator::make($request->all(), [
            'provider' => 'required|string|in:google,apple',
            'id_token' => 'required|string',
            'device_id' => 'nullable|string',
            'device_name' => 'nullable|string',
            'platform' => 'nullable|string|in:ios,android,web,windows,macos,linux',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => 'Parameter social login tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $clientId = $request->get('resolved_client_id', 'kreavana_app');
        $provider = $request->provider;
        $idToken = $request->id_token;

        try {
            if ($provider === 'google') {
                $googleData = $this->verifyGoogleToken($idToken);
                if (!$googleData) {
                    return response()->json([
                        'status' => false,
                        'message' => 'Token Google tidak valid atau kedaluwarsa.',
                    ], 401);
                }

                $email = strtolower($googleData['email']);
                $name = $googleData['name'] ?? $request->name ?? 'User';
                $avatar = $googleData['picture'] ?? null;
            } else {
                return response()->json([
                    'status' => false,
                    'message' => 'Provider belum didukung.',
                ], 400);
            }

            // Find or create Universal User
            $user = User::where('email', $email)->first();
            $isNewUser = false;

            if (!$user) {
                // Generate a unique username
                $baseUsername = strtolower(preg_replace('/[^a-zA-Z0-9_]/', '', explode('@', $email)[0]));
                $username = $baseUsername;
                $counter = 1;
                while (User::where('username', $username)->exists()) {
                    $username = $baseUsername . $counter++;
                }

                $user = User::create([
                    'username' => $username,
                    'email' => $email,
                    'full_name' => $name,
                    'display_name' => $name,
                    'avatar_url' => $avatar,
                    'locale' => 'id',
                    'timezone' => 'Asia/Jakarta',
                    'last_login_at' => now(),
                ]);

                UserCredential::create([
                    'user_id' => $user->id,
                    'password_hash' => Hash::make(\Illuminate\Support\Str::random(16)),
                    'is_email_verified' => true,
                    'email_verified_at' => now(),
                    'password_changed_at' => now(),
                ]);

                $isNewUser = true;
            } else {
                $user->update([
                    'last_login_at' => now(),
                    'avatar_url' => $user->avatar_url ?? $avatar,
                ]);

                // Ensure email verified
                if ($user->credential && !$user->credential->is_email_verified) {
                    $user->credential->update([
                        'is_email_verified' => true,
                        'email_verified_at' => now(),
                    ]);
                }

                // Enforce 2FA / MFA Challenge on Social Login too if enabled on UserCredential
                $cred = $user->credential;
                if ($cred && $cred->two_factor_enabled && !empty($cred->two_factor_secret)) {
                    if ($cred->mfa_locked_until && $cred->mfa_locked_until->isFuture()) {
                        return response()->json([
                            'status' => false,
                            'message' => 'Verifikasi 2FA dikunci sementara karena terlalu banyak percobaan gagal.',
                            'error_code' => 'mfa_temporarily_locked',
                        ], 429);
                    }

                    return $this->issueMfaChallengeResponse($user, $clientId, 'social_' . $provider, $request);
                }
            }

            // Register Device if provided
            if ($request->device_id) {
                UserDevice::updateOrCreate(
                    ['user_id' => $user->id, 'device_id' => $request->device_id],
                    [
                        'device_name' => $request->device_name,
                        'platform' => $request->platform ?? 'web',
                        'last_active_at' => now(),
                    ]
                );
            }

            // Issue tokens
            $tokens = $this->tokenService->createTokensForUser(
                $user,
                $clientId,
                $request->device_id,
                $request->ip(),
                $request->userAgent()
            );

            return response()->json([
                'status' => true,
                'message' => 'Login Google berhasil.',
                'data' => [
                    'is_new_user' => $isNewUser,
                    'user' => [
                        'id' => $user->id,
                        'username' => $user->username,
                        'email' => $user->email,
                        'phone' => $user->phone,
                        'full_name' => $user->full_name,
                        'avatar_url' => $user->avatar_url,
                        'is_email_verified' => true,
                        'is_kyc_verified' => $user->kyc?->status === 'approved',
                        'two_factor_enabled' => false,
                    ],
                    'tokens' => $tokens,
                ],
            ]);
        } catch (\Throwable $e) {
            return response()->json([
                'status' => false,
                'message' => 'Terjadi kesalahan saat memproses login sosial.',
                'error' => (app()->environment(['local', 'testing']) && config('app.debug')) ? $e->getMessage() : null,
            ], 500);
        }
    }

    /**
     * Issue an opaque, single-use, short-lived MFA login challenge (no JWT access/refresh tokens issued yet).
     */
    private function issueMfaChallengeResponse(User $user, string $clientId, string $authMethod, Request $request)
    {
        // Opportunistic lightweight cleanup (5% probability) to keep mfa_login_challenges table tiny 24/7
        if (random_int(1, 20) === 1) {
            \App\Models\MfaLoginChallenge::where('expires_at', '<', now()->subHour())->delete();
        }

        $rawChallengeToken = \Illuminate\Support\Str::random(64);
        \App\Models\MfaLoginChallenge::create([
            'user_id' => $user->id,
            'client_id' => $clientId,
            'token_hash' => hash('sha256', $rawChallengeToken),
            'auth_method' => $authMethod,
            'device_id' => $request->input('device_id'),
            'device_name' => $request->input('device_name'),
            'platform' => $request->input('platform', 'web'),
            'ip_address' => $request->ip(),
            'user_agent' => substr((string) $request->userAgent(), 0, 255),
            'attempts' => 0,
            'expires_at' => now()->addMinutes(5),
        ]);

        return response()->json([
            'status' => true,
            'requires_2fa' => true,
            'message' => 'Masukkan kode 6 digit dari aplikasi Authenticator Anda untuk melanjutkan.',
            'data' => [
                'requires_2fa' => true,
                'mfa_token' => $rawChallengeToken,
                'expires_in' => 300,
                'masked_email' => $this->maskEmail((string) $user->email),
                'user' => [
                    'id' => $user->id,
                    'username' => $user->username,
                    'email' => $user->email,
                    'two_factor_enabled' => true,
                ],
            ],
        ]);
    }

    private function maskEmail(string $email): string
    {
        if (!str_contains($email, '@')) {
            return $email;
        }
        [$local, $domain] = explode('@', $email, 2);
        $visible = substr($local, 0, min(2, strlen($local)));
        return $visible . str_repeat('*', max(3, strlen($local) - strlen($visible))) . '@' . $domain;
    }

    /**
     * Verify Google ID Token (supports Google tokeninfo & Firebase RS256 ID tokens).
     */
    private function verifyGoogleToken(string $idToken): ?array
    {
        try {
            $firebasePayload = $this->verifyFirebaseIdToken($idToken);
            if ($firebasePayload) {
                return $firebasePayload;
            }

            $response = \Illuminate\Support\Facades\Http::withOptions([
                'verify' => !app()->environment('local'),
                'timeout' => 15,
            ])->get('https://oauth2.googleapis.com/tokeninfo', [
                'id_token' => $idToken,
            ]);

            if ($response->successful()) {
                $payload = $response->json();
                if (!empty($payload['email'])) {
                    return $payload;
                }
            }
        } catch (\Throwable) {
            // Ignore error
        }

        return null;
    }

    /**
     * Verify Firebase ID Token signature against Google's x509 public keys.
     */
    private function verifyFirebaseIdToken(string $idToken): ?array
    {
        $parts = explode('.', $idToken);
        if (count($parts) !== 3) {
            return null;
        }

        try {
            $decodeSegment = static function (string $segment): ?string {
                $b64 = strtr($segment, '-_', '+/');
                $b64 .= str_repeat('=', (4 - strlen($b64) % 4) % 4);
                $decoded = base64_decode($b64, true);
                return $decoded === false ? null : $decoded;
            };

            $headerJson = $decodeSegment($parts[0]);
            $payloadJson = $decodeSegment($parts[1]);
            $signature = $decodeSegment($parts[2]);

            if ($headerJson === null || $payloadJson === null || $signature === null) {
                return null;
            }

            $header = json_decode($headerJson, true);
            $payload = json_decode($payloadJson, true);
            $kid = $header['kid'] ?? null;

            if (!is_array($header) || !is_array($payload) || !$kid || empty($payload['email'])) {
                return null;
            }

            if (!str_starts_with((string) ($payload['iss'] ?? ''), 'https://securetoken.google.com/')) {
                return null;
            }

            $projectId = env('FIREBASE_PROJECT_ID');
            if ($projectId && ($payload['aud'] ?? '') !== $projectId) {
                return null;
            }

            if (($payload['exp'] ?? 0) < time()) {
                return null;
            }

            $keysResponse = \Illuminate\Support\Facades\Http::withOptions([
                'verify' => !app()->environment('local'),
                'timeout' => 15,
            ])->get('https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com');

            if ($keysResponse->failed()) {
                return null;
            }

            $certs = $keysResponse->json();
            if (!is_array($certs) || empty($certs[$kid])) {
                return null;
            }

            $verified = openssl_verify($parts[0] . '.' . $parts[1], $signature, $certs[$kid], OPENSSL_ALGO_SHA256);
            if ($verified !== 1) {
                return null;
            }

            return [
                'sub' => $payload['sub'] ?? $payload['user_id'] ?? '',
                'email' => $payload['email'],
                'name' => $payload['name'] ?? '',
                'picture' => $payload['picture'] ?? null,
                'email_verified' => $payload['email_verified'] ?? false,
            ];
        } catch (\Throwable) {
            return null;
        }
    }
}
