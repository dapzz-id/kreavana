<?php

namespace App\Http\Controllers;

use App\Models\MfaLoginChallenge;
use App\Models\User;
use App\Models\UserCredential;
use App\Models\UserDevice;
use App\Services\TokenService;
use App\Services\TotpService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Validator;

class MfaController
{
    private const MAX_CHALLENGE_ATTEMPTS = 5;
    private const MAX_MFA_FAILED_BEFORE_LOCK = 10;
    private const MFA_LOCKOUT_MINUTES = 15;
    private const SETUP_EXPIRY_MINUTES = 15;

    public function __construct(
        protected TotpService $totpService,
        protected TokenService $tokenService
    ) {}

    /**
     * Public V1 Endpoint (protected by client.app HMAC + throttle):
     * Complete second-factor login using a 6-digit Authenticator TOTP code or an 8-char Recovery Code.
     */
    public function verifyLoginChallenge(Request $request): JsonResponse
    {
        $validator = Validator::make($request->all(), [
            'mfa_token' => 'required|string|size:64|alpha_num',
            'code' => 'required|string|min:6|max:20',
            'device_id' => 'nullable|string|max:191',
            'device_name' => 'nullable|string|max:191',
            'platform' => 'nullable|string|in:ios,android,web,windows,macos,linux',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => 'Parameter verifikasi 2FA tidak valid.',
                'errors' => $validator->errors(),
            ], 422);
        }

        $validated = $validator->validated();
        $clientId = (string) $request->get('resolved_client_id', 'kreavana_app');
        $tokenHash = hash('sha256', (string) $validated['mfa_token']);
        $inputCode = trim((string) $validated['code']);

        $result = DB::transaction(function () use ($tokenHash, $clientId, $inputCode, $validated, $request) {
            $challenge = MfaLoginChallenge::where('token_hash', $tokenHash)
                ->lockForUpdate()
                ->first();

            if (!$challenge || $challenge->client_id !== $clientId) {
                return ['error' => 'invalid_challenge', 'status' => 401, 'message' => 'Sesi verifikasi 2FA tidak valid atau sudah berakhir. Silakan login kembali.'];
            }

            if ($challenge->consumed_at !== null || $challenge->expires_at->isPast()) {
                return ['error' => 'challenge_expired', 'status' => 401, 'message' => 'Batas waktu verifikasi 2FA telah habis. Silakan login kembali.'];
            }

            if ($challenge->attempts >= self::MAX_CHALLENGE_ATTEMPTS) {
                return ['error' => 'challenge_attempts_exceeded', 'status' => 429, 'message' => 'Terlalu banyak percobaan kode salah. Silakan ulangi proses login.'];
            }

            $user = User::where('id', $challenge->user_id)->first();
            if (!$user || !$user->is_active || $user->is_suspended) {
                $challenge->update(['consumed_at' => now()]);
                return ['error' => 'account_suspended', 'status' => 403, 'message' => 'Akun dinonaktifkan atau ditangguhkan.'];
            }

            $credential = UserCredential::where('user_id', $user->id)->lockForUpdate()->first();
            if (!$credential || !$credential->two_factor_enabled || !$credential->two_factor_secret) {
                $challenge->update(['consumed_at' => now()]);
                return ['error' => 'mfa_not_configured', 'status' => 400, 'message' => 'Autentikasi 2FA tidak aktif pada akun ini.'];
            }

            if ($credential->mfa_locked_until && $credential->mfa_locked_until->isFuture()) {
                return [
                    'error' => 'mfa_temporarily_locked',
                    'status' => 429,
                    'message' => 'Verifikasi 2FA dikunci sementara karena terlalu banyak percobaan gagal. Silakan coba beberapa menit lagi.',
                ];
            }

            $secret = $this->totpService->decryptSecret($credential->two_factor_secret);
            if (!$secret) {
                return ['error' => 'mfa_secret_corrupted', 'status' => 500, 'message' => 'Konfigurasi kunci 2FA tidak dapat dibaca.'];
            }

            $usedRecoveryCode = false;
            $matchedSlice = $this->totpService->verifyCode(
                $secret,
                $inputCode,
                $credential->two_factor_last_used_slice
            );

            $recoveryResult = null;
            if ($matchedSlice === null) {
                $recoveryResult = $this->totpService->consumeRecoveryCode(
                    $credential->two_factor_recovery_codes,
                    $inputCode
                );
                if ($recoveryResult !== null) {
                    $usedRecoveryCode = true;
                }
            }

            if ($matchedSlice === null && !$usedRecoveryCode) {
                $newChallengeAttempts = $challenge->attempts + 1;
                $challengeUpdate = ['attempts' => $newChallengeAttempts];
                if ($newChallengeAttempts >= self::MAX_CHALLENGE_ATTEMPTS) {
                    $challengeUpdate['consumed_at'] = now();
                }
                $challenge->update($challengeUpdate);

                $newFailed = $credential->mfa_failed_attempts + 1;
                if ($newFailed >= self::MAX_MFA_FAILED_BEFORE_LOCK) {
                    $credential->update([
                        'mfa_failed_attempts' => 0,
                        'mfa_locked_until' => now()->addMinutes(self::MFA_LOCKOUT_MINUTES),
                    ]);
                    return [
                        'error' => 'mfa_temporarily_locked',
                        'status' => 429,
                        'message' => 'Akun dikunci sementara selama 15 menit karena terlalu banyak percobaan 2FA gagal.',
                    ];
                }

                $credential->update(['mfa_failed_attempts' => $newFailed]);

                if ($newChallengeAttempts >= self::MAX_CHALLENGE_ATTEMPTS) {
                    return [
                        'error' => 'challenge_attempts_exceeded',
                        'status' => 429,
                        'message' => 'Batas percobaan 2FA terlampaui. Silakan ulangi login dari awal.',
                    ];
                }

                return [
                    'error' => 'invalid_mfa_code',
                    'status' => 422,
                    'message' => 'Kode Authenticator atau kode pemulihan tidak valid atau sudah pernah digunakan.',
                ];
            }

            // Valid TOTP or Recovery Code — consume challenge atomically
            $challenge->update(['consumed_at' => now()]);

            $credUpdate = [
                'mfa_failed_attempts' => 0,
                'mfa_locked_until' => null,
                'failed_login_attempts' => 0,
            ];
            if ($matchedSlice !== null) {
                $credUpdate['two_factor_last_used_slice'] = $matchedSlice;
            }
            if ($usedRecoveryCode && $recoveryResult !== null) {
                $credUpdate['two_factor_recovery_codes'] = $recoveryResult['hashes_json'];
            }
            $credential->update($credUpdate);
            $user->update(['last_login_at' => now()]);

            $deviceId = $validated['device_id'] ?? $challenge->device_id;
            $deviceName = $validated['device_name'] ?? $challenge->device_name;
            $platform = $validated['platform'] ?? $challenge->platform ?? 'web';

            if ($deviceId) {
                UserDevice::updateOrCreate(
                    ['user_id' => $user->id, 'device_id' => $deviceId],
                    [
                        'device_name' => $deviceName,
                        'platform' => $platform,
                        'last_active_at' => now(),
                    ]
                );
            }

            $tokens = $this->tokenService->createTokensForUser(
                $user,
                $clientId,
                $deviceId,
                $request->ip(),
                $request->userAgent()
            );

            $remainingRecovery = $usedRecoveryCode
                ? ($recoveryResult['remaining'] ?? 0)
                : $this->totpService->countRemainingRecoveryCodes($credential->two_factor_recovery_codes);

            return [
                'success' => true,
                'user' => $user,
                'tokens' => $tokens,
                'used_recovery_code' => $usedRecoveryCode,
                'recovery_codes_remaining' => $remainingRecovery,
            ];
        });

        if (empty($result['success'])) {
            return response()->json([
                'status' => false,
                'message' => $result['message'] ?? 'Verifikasi 2FA gagal.',
                'error_code' => $result['error'] ?? 'mfa_verification_failed',
            ], $result['status'] ?? 422);
        }

        /** @var User $user */
        $user = $result['user'];

        return response()->json([
            'status' => true,
            'message' => $result['used_recovery_code']
                ? 'Login berhasil menggunakan kode pemulihan darurat.'
                : 'Verifikasi 2FA berhasil.',
            'data' => [
                'used_recovery_code' => $result['used_recovery_code'],
                'recovery_codes_remaining' => $result['recovery_codes_remaining'],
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
                    'two_factor_enabled' => true,
                ],
                'tokens' => $result['tokens'],
            ],
        ]);
    }

    /**
     * Internal S2S: Get current 2FA status for an authenticated user.
     */
    public function internalStatus(Request $request): JsonResponse
    {
        $resolved = $this->resolveInternalUser($request);
        if ($resolved instanceof JsonResponse) {
            return $resolved;
        }

        $credential = $resolved->credential;
        $enabled = (bool) ($credential?->two_factor_enabled);
        $hasPending = !$enabled
            && !empty($credential?->two_factor_pending_secret)
            && $credential?->two_factor_pending_expires_at
            && $credential->two_factor_pending_expires_at->isFuture();

        return response()->json([
            'status' => true,
            'data' => [
                'two_factor_enabled' => $enabled,
                'two_factor_type' => $enabled ? ($credential?->two_factor_type ?? 'totp') : null,
                'confirmed_at' => $credential?->two_factor_confirmed_at?->toIso8601String(),
                'recovery_codes_remaining' => $enabled
                    ? $this->totpService->countRemainingRecoveryCodes($credential?->two_factor_recovery_codes)
                    : 0,
                'has_pending_setup' => $hasPending,
            ],
        ]);
    }

    /**
     * Internal S2S: Initiate TOTP 2FA setup (requires current_password verification).
     * Stores encrypted pending secret ONLY — does NOT enable 2FA until confirmed with a valid 6-digit code.
     */
    public function internalSetup(Request $request): JsonResponse
    {
        $resolved = $this->resolveInternalUser($request);
        if ($resolved instanceof JsonResponse) {
            return $resolved;
        }

        $validator = Validator::make($request->all(), [
            'current_password' => 'required|string|max:255',
        ], [
            'current_password.required' => 'Kata sandi saat ini wajib diisi untuk mengaktifkan 2FA.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => $validator->errors()->first(),
                'errors' => $validator->errors(),
            ], 422);
        }

        $validated = $validator->validated();

        $outcome = DB::transaction(function () use ($resolved, $validated) {
            $credential = UserCredential::where('user_id', $resolved->id)->lockForUpdate()->first();
            if (!$credential) {
                return ['error' => 'credential_missing', 'status' => 404, 'message' => 'Kredensial akun belum tersedia. Silakan atur kata sandi terlebih dahulu.'];
            }

            if ($credential->mfa_locked_until && $credential->mfa_locked_until->isFuture()) {
                return ['error' => 'mfa_temporarily_locked', 'status' => 429, 'message' => 'Operasi keamanan dikunci sementara karena terlalu banyak percobaan gagal.'];
            }

            if ($credential->two_factor_enabled) {
                return ['error' => 'mfa_already_enabled', 'status' => 409, 'message' => 'Autentikasi dua faktor (2FA) sudah aktif pada akun Anda.'];
            }

            if (!Hash::check((string) $validated['current_password'], $credential->password_hash)) {
                $newFailed = $credential->mfa_failed_attempts + 1;
                if ($newFailed >= self::MAX_MFA_FAILED_BEFORE_LOCK) {
                    $credential->update([
                        'mfa_failed_attempts' => 0,
                        'mfa_locked_until' => now()->addMinutes(self::MFA_LOCKOUT_MINUTES),
                    ]);
                } else {
                    $credential->update(['mfa_failed_attempts' => $newFailed]);
                }

                return ['error' => 'invalid_password', 'status' => 422, 'message' => 'Kata sandi saat ini salah.'];
            }

            $plainSecret = $this->totpService->generateSecret(20);
            $encryptedSecret = $this->totpService->encryptSecret($plainSecret);
            $expiresAt = now()->addMinutes(self::SETUP_EXPIRY_MINUTES);

            $credential->update([
                'two_factor_pending_secret' => $encryptedSecret,
                'two_factor_pending_expires_at' => $expiresAt,
                'mfa_failed_attempts' => 0,
                'mfa_locked_until' => null,
            ]);

            $accountLabel = $resolved->email ?: $resolved->username;
            $issuer = 'Kreavana';

            return [
                'success' => true,
                'data' => [
                    'secret' => $plainSecret,
                    'formatted_secret' => $this->totpService->formatSecretForDisplay($plainSecret),
                    'otpauth_uri' => $this->totpService->buildOtpAuthUri($plainSecret, $accountLabel, $issuer),
                    'issuer' => $issuer,
                    'account_name' => $accountLabel,
                    'algorithm' => 'SHA1',
                    'digits' => TotpService::DIGITS,
                    'period' => TotpService::PERIOD_SECONDS,
                    'expires_in' => self::SETUP_EXPIRY_MINUTES * 60,
                ],
            ];
        });

        if (empty($outcome['success'])) {
            return response()->json([
                'status' => false,
                'message' => $outcome['message'],
                'error_code' => $outcome['error'],
            ], $outcome['status']);
        }

        return response()->json([
            'status' => true,
            'message' => 'Kunci rahasia 2FA berhasil dibuat. Pindai kode QR atau masukkan kode manual di aplikasi Authenticator Anda.',
            'data' => $outcome['data'],
        ]);
    }

    /**
     * Internal S2S: Confirm TOTP setup with a valid 6-digit Authenticator code, activate 2FA, and issue 8 recovery codes.
     */
    public function internalConfirm(Request $request): JsonResponse
    {
        $resolved = $this->resolveInternalUser($request);
        if ($resolved instanceof JsonResponse) {
            return $resolved;
        }

        $validator = Validator::make($request->all(), [
            'code' => 'required|string|regex:/^\s*\d{3}[\s\-]?\d{3}\s*$/',
        ], [
            'code.required' => 'Kode verifikasi 6 digit wajib diisi.',
            'code.regex' => 'Kode verifikasi harus berupa 6 digit angka dari aplikasi Authenticator.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => $validator->errors()->first(),
                'errors' => $validator->errors(),
            ], 422);
        }

        $validated = $validator->validated();
        $code = (string) preg_replace('/\D/', '', (string) $validated['code']);

        $outcome = DB::transaction(function () use ($resolved, $code) {
            $credential = UserCredential::where('user_id', $resolved->id)->lockForUpdate()->first();
            if (!$credential) {
                return ['error' => 'credential_missing', 'status' => 404, 'message' => 'Kredensial akun tidak ditemukan.'];
            }

            if ($credential->mfa_locked_until && $credential->mfa_locked_until->isFuture()) {
                return ['error' => 'mfa_temporarily_locked', 'status' => 429, 'message' => 'Aktivasi 2FA dikunci sementara karena terlalu banyak percobaan gagal.'];
            }

            if ($credential->two_factor_enabled) {
                return ['error' => 'mfa_already_enabled', 'status' => 409, 'message' => 'Autentikasi 2FA sudah aktif.'];
            }

            if (empty($credential->two_factor_pending_secret) || !$credential->two_factor_pending_expires_at) {
                return ['error' => 'setup_not_started', 'status' => 400, 'message' => 'Sesi pengaturan 2FA belum dimulai. Silakan mulai dari langkah pembuatan kode QR.'];
            }

            if ($credential->two_factor_pending_expires_at->isPast()) {
                $credential->update([
                    'two_factor_pending_secret' => null,
                    'two_factor_pending_expires_at' => null,
                ]);
                return ['error' => 'setup_expired', 'status' => 422, 'message' => 'Waktu pengaturan 2FA telah habis (15 menit). Silakan buat kode QR baru.'];
            }

            $plainSecret = $this->totpService->decryptSecret($credential->two_factor_pending_secret);
            if (!$plainSecret) {
                return ['error' => 'mfa_secret_corrupted', 'status' => 500, 'message' => 'Kunci sementara 2FA tidak valid. Silakan ulangi pengaturan.'];
            }

            $matchedSlice = $this->totpService->verifyCode($plainSecret, $code, $credential->two_factor_last_used_slice);
            if ($matchedSlice === null) {
                $newFailed = $credential->mfa_failed_attempts + 1;
                if ($newFailed >= self::MAX_MFA_FAILED_BEFORE_LOCK) {
                    $credential->update([
                        'mfa_failed_attempts' => 0,
                        'mfa_locked_until' => now()->addMinutes(self::MFA_LOCKOUT_MINUTES),
                    ]);
                    return ['error' => 'mfa_temporarily_locked', 'status' => 429, 'message' => 'Terlalu banyak percobaan salah. Silakan tunggu 15 menit.'];
                }
                $credential->update(['mfa_failed_attempts' => $newFailed]);

                return ['error' => 'invalid_mfa_code', 'status' => 422, 'message' => 'Kode 6 digit tidak cocok. Pastikan waktu di ponsel Anda otomatis (sinkron) dan coba kode terbaru.'];
            }

            $recovery = $this->totpService->generateRecoveryCodes(8);
            $confirmedAt = now();

            $credential->update([
                'two_factor_enabled' => true,
                'two_factor_type' => 'totp',
                'two_factor_secret' => $this->totpService->encryptSecret($plainSecret),
                'two_factor_pending_secret' => null,
                'two_factor_pending_expires_at' => null,
                'two_factor_recovery_codes' => json_encode($recovery['hashes']),
                'two_factor_confirmed_at' => $confirmedAt,
                'two_factor_last_used_slice' => $matchedSlice,
                'mfa_failed_attempts' => 0,
                'mfa_locked_until' => null,
            ]);

            return [
                'success' => true,
                'confirmed_at' => $confirmedAt->toIso8601String(),
                'recovery_codes' => $recovery['plain'],
            ];
        });

        if (empty($outcome['success'])) {
            return response()->json([
                'status' => false,
                'message' => $outcome['message'],
                'error_code' => $outcome['error'],
            ], $outcome['status']);
        }

        return response()->json([
            'status' => true,
            'message' => 'Autentikasi Dua Faktor (2FA) berhasil diaktifkan! Simpan kode pemulihan darurat Anda di tempat aman.',
            'data' => [
                'two_factor_enabled' => true,
                'confirmed_at' => $outcome['confirmed_at'],
                'recovery_codes' => $outcome['recovery_codes'],
                'recovery_codes_remaining' => count($outcome['recovery_codes']),
            ],
        ]);
    }

    /**
     * Internal S2S: Disable 2FA (Step-Up Auth: requires BOTH current_password AND valid TOTP or Recovery Code).
     */
    public function internalDisable(Request $request): JsonResponse
    {
        $resolved = $this->resolveInternalUser($request);
        if ($resolved instanceof JsonResponse) {
            return $resolved;
        }

        $validator = Validator::make($request->all(), [
            'current_password' => 'required|string|max:255',
            'code' => 'required|string|min:6|max:20',
        ], [
            'current_password.required' => 'Kata sandi saat ini wajib diisi.',
            'code.required' => 'Kode Authenticator atau kode pemulihan wajib diisi untuk menonaktifkan 2FA.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => $validator->errors()->first(),
                'errors' => $validator->errors(),
            ], 422);
        }

        $validated = $validator->validated();

        $outcome = DB::transaction(function () use ($resolved, $validated) {
            $credential = UserCredential::where('user_id', $resolved->id)->lockForUpdate()->first();
            if (!$credential || !$credential->two_factor_enabled) {
                return ['error' => 'mfa_not_enabled', 'status' => 400, 'message' => 'Autentikasi 2FA belum aktif pada akun ini.'];
            }

            if ($credential->mfa_locked_until && $credential->mfa_locked_until->isFuture()) {
                return ['error' => 'mfa_temporarily_locked', 'status' => 429, 'message' => 'Operasi 2FA dikunci sementara karena terlalu banyak percobaan gagal.'];
            }

            $passwordOk = Hash::check((string) $validated['current_password'], $credential->password_hash);
            $secret = $this->totpService->decryptSecret($credential->two_factor_secret);
            $codeInput = trim((string) $validated['code']);

            $codeOk = false;
            if ($passwordOk && $secret) {
                $matchedSlice = $this->totpService->verifyCode($secret, $codeInput, $credential->two_factor_last_used_slice);
                if ($matchedSlice !== null) {
                    $codeOk = true;
                } elseif ($this->totpService->consumeRecoveryCode($credential->two_factor_recovery_codes, $codeInput) !== null) {
                    $codeOk = true;
                }
            }

            if (!$passwordOk || !$codeOk) {
                $newFailed = $credential->mfa_failed_attempts + 1;
                if ($newFailed >= self::MAX_MFA_FAILED_BEFORE_LOCK) {
                    $credential->update([
                        'mfa_failed_attempts' => 0,
                        'mfa_locked_until' => now()->addMinutes(self::MFA_LOCKOUT_MINUTES),
                    ]);
                    return ['error' => 'mfa_temporarily_locked', 'status' => 429, 'message' => 'Terlalu banyak percobaan gagal. Silakan tunggu 15 menit.'];
                }
                $credential->update(['mfa_failed_attempts' => $newFailed]);

                return [
                    'error' => !$passwordOk ? 'invalid_password' : 'invalid_mfa_code',
                    'status' => 422,
                    'message' => !$passwordOk
                        ? 'Kata sandi saat ini salah.'
                        : 'Kode Authenticator atau kode pemulihan tidak valid.',
                ];
            }

            $credential->update([
                'two_factor_enabled' => false,
                'two_factor_type' => null,
                'two_factor_secret' => null,
                'two_factor_pending_secret' => null,
                'two_factor_pending_expires_at' => null,
                'two_factor_recovery_codes' => null,
                'two_factor_confirmed_at' => null,
                'two_factor_last_used_slice' => null,
                'mfa_failed_attempts' => 0,
                'mfa_locked_until' => null,
            ]);

            MfaLoginChallenge::where('user_id', $resolved->id)->whereNull('consumed_at')->update(['consumed_at' => now()]);

            return ['success' => true];
        });

        if (empty($outcome['success'])) {
            return response()->json([
                'status' => false,
                'message' => $outcome['message'],
                'error_code' => $outcome['error'],
            ], $outcome['status']);
        }

        return response()->json([
            'status' => true,
            'message' => 'Autentikasi Dua Faktor (2FA) telah dinonaktifkan.',
            'data' => [
                'two_factor_enabled' => false,
            ],
        ]);
    }

    /**
     * Internal S2S: Regenerate 8 new single-use recovery codes (requires current_password + live 6-digit TOTP code).
     */
    public function internalRegenerateRecoveryCodes(Request $request): JsonResponse
    {
        $resolved = $this->resolveInternalUser($request);
        if ($resolved instanceof JsonResponse) {
            return $resolved;
        }

        $validator = Validator::make($request->all(), [
            'current_password' => 'required|string|max:255',
            'code' => 'required|string|regex:/^\s*\d{3}[\s\-]?\d{3}\s*$/',
        ], [
            'current_password.required' => 'Kata sandi saat ini wajib diisi.',
            'code.required' => 'Kode 6 digit dari aplikasi Authenticator wajib diisi.',
            'code.regex' => 'Masukkan 6 digit angka dari aplikasi Authenticator Anda.',
        ]);

        if ($validator->fails()) {
            return response()->json([
                'status' => false,
                'message' => $validator->errors()->first(),
                'errors' => $validator->errors(),
            ], 422);
        }

        $validated = $validator->validated();
        $code = (string) preg_replace('/\D/', '', (string) $validated['code']);

        $outcome = DB::transaction(function () use ($resolved, $validated, $code) {
            $credential = UserCredential::where('user_id', $resolved->id)->lockForUpdate()->first();
            if (!$credential || !$credential->two_factor_enabled || !$credential->two_factor_secret) {
                return ['error' => 'mfa_not_enabled', 'status' => 400, 'message' => 'Autentikasi 2FA belum aktif pada akun ini.'];
            }

            if ($credential->mfa_locked_until && $credential->mfa_locked_until->isFuture()) {
                return ['error' => 'mfa_temporarily_locked', 'status' => 429, 'message' => 'Operasi 2FA dikunci sementara karena terlalu banyak percobaan gagal.'];
            }

            $passwordOk = Hash::check((string) $validated['current_password'], $credential->password_hash);
            $secret = $this->totpService->decryptSecret($credential->two_factor_secret);
            $matchedSlice = ($passwordOk && $secret)
                ? $this->totpService->verifyCode($secret, $code, $credential->two_factor_last_used_slice)
                : null;

            if (!$passwordOk || $matchedSlice === null) {
                $newFailed = $credential->mfa_failed_attempts + 1;
                if ($newFailed >= self::MAX_MFA_FAILED_BEFORE_LOCK) {
                    $credential->update([
                        'mfa_failed_attempts' => 0,
                        'mfa_locked_until' => now()->addMinutes(self::MFA_LOCKOUT_MINUTES),
                    ]);
                    return ['error' => 'mfa_temporarily_locked', 'status' => 429, 'message' => 'Terlalu banyak percobaan gagal. Silakan tunggu 15 menit.'];
                }
                $credential->update(['mfa_failed_attempts' => $newFailed]);

                return [
                    'error' => !$passwordOk ? 'invalid_password' : 'invalid_mfa_code',
                    'status' => 422,
                    'message' => !$passwordOk
                        ? 'Kata sandi saat ini salah.'
                        : 'Kode 6 digit Authenticator tidak valid atau sudah pernah digunakan.',
                ];
            }

            $recovery = $this->totpService->generateRecoveryCodes(8);
            $credential->update([
                'two_factor_recovery_codes' => json_encode($recovery['hashes']),
                'two_factor_last_used_slice' => $matchedSlice,
                'mfa_failed_attempts' => 0,
                'mfa_locked_until' => null,
            ]);

            return [
                'success' => true,
                'recovery_codes' => $recovery['plain'],
            ];
        });

        if (empty($outcome['success'])) {
            return response()->json([
                'status' => false,
                'message' => $outcome['message'],
                'error_code' => $outcome['error'],
            ], $outcome['status']);
        }

        return response()->json([
            'status' => true,
            'message' => 'Kode pemulihan darurat baru berhasil dibuat. Kode pemulihan lama kini sudah tidak berlaku.',
            'data' => [
                'recovery_codes' => $outcome['recovery_codes'],
                'recovery_codes_remaining' => count($outcome['recovery_codes']),
            ],
        ]);
    }

    private function resolveInternalUser(Request $request): User|JsonResponse
    {
        $userId = trim((string) $request->input('user_id', ''));
        $currentEmail = strtolower(trim((string) ($request->input('current_email') ?? $request->input('email') ?? '')));
        $currentUsername = strtolower(trim((string) ($request->input('current_username') ?? $request->input('username') ?? '')));

        if ($userId === '' && $currentEmail === '' && $currentUsername === '') {
            return response()->json([
                'status' => false,
                'message' => 'Parameter identitas pengguna diperlukan.',
            ], 422);
        }

        $user = null;
        if ($userId !== '') {
            $user = User::find($userId);
        }
        if (!$user && $currentEmail !== '') {
            $user = User::whereRaw('LOWER(email) = ?', [$currentEmail])->first();
        }
        if (!$user && $currentUsername !== '') {
            $user = User::whereRaw('LOWER(username) = ?', [$currentUsername])->first();
        }

        if (!$user) {
            return response()->json([
                'status' => false,
                'message' => 'Akun identitas universal tidak ditemukan.',
            ], 404);
        }

        return $user;
    }
}
