<?php

namespace App\Http\Controllers\Auth;

use App\Enums\RoleType;
use App\Http\Controllers\Controller;
use App\Models\AuthLog;
use App\Models\User;
use App\Services\UsersApiClient;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Crypt;

class MfaController extends Controller
{
    use AuthResponder;

    /**
     * Public Endpoint: Complete 2FA / MFA Login Challenge with a 6-digit Authenticator code or Recovery Code.
     */
    public function verifyChallenge(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'mfa_token' => 'required|string|min:32|max:4096',
            'code' => 'required|string|min:6|max:20',
        ], [
            'mfa_token.required' => 'Token sesi verifikasi 2FA tidak ditemukan.',
            'code.required' => 'Masukkan kode 6 digit Authenticator atau kode pemulihan darurat.',
            'code.min' => 'Kode verifikasi minimal 6 karakter.',
        ]);

        if (!UsersApiClient::isEnabled()) {
            return response()->json([
                'status' => false,
                'message' => 'Layanan autentikasi sedang tidak dapat dijangkau. Silakan coba beberapa saat lagi.',
            ], 503);
        }

        try {
            $decoded = json_decode(Crypt::decryptString((string) $validated['mfa_token']), true);
        } catch (\Throwable) {
            return response()->json([
                'status' => false,
                'message' => 'Sesi verifikasi 2FA tidak valid atau telah kedaluwarsa. Silakan login kembali.',
                'error_code' => 'invalid_challenge',
            ], 401);
        }

        if (
            !is_array($decoded)
            || empty($decoded['iam_mfa_token'])
            || ((int) ($decoded['exp'] ?? 0)) < time()
        ) {
            return response()->json([
                'status' => false,
                'message' => 'Batas waktu verifikasi 2FA telah habis. Silakan ulangi proses login.',
                'error_code' => 'challenge_expired',
            ], 401);
        }

        $iamMfaToken = (string) $decoded['iam_mfa_token'];
        $requiredRoleValue = $decoded['required_role'] ?? null;
        $requiredRole = is_string($requiredRoleValue) ? RoleType::tryFrom($requiredRoleValue) : null;
        $isNewSocialUser = (bool) ($decoded['is_new_user'] ?? false);

        $proxyResult = UsersApiClient::verifyMfaLogin(
            $iamMfaToken,
            trim((string) $validated['code']),
            [
                'ip' => $request->ip(),
                'user_agent' => substr((string) $request->userAgent(), 0, 255),
            ]
        );

        if (!$proxyResult['success']) {
            AuthLog::create([
                'user_id' => null,
                'action' => 'login_mfa_failed',
                'ip_address' => $request->ip(),
                'user_agent' => substr((string) $request->userAgent(), 0, 255),
            ]);

            $status = (int) ($proxyResult['status'] ?? 422);
            if ($status < 400 || $status > 599) {
                $status = 422;
            }

            return response()->json([
                'status' => false,
                'message' => $proxyResult['message'] ?? 'Kode verifikasi 2FA tidak valid.',
                'error_code' => $proxyResult['error_code'] ?? 'invalid_mfa_code',
            ], $status);
        }

        $userApiData = $proxyResult['data']['user'] ?? [];
        $userApiData['is_email_verified'] = true;
        $userApiData['two_factor_enabled'] = true;

        $user = UsersApiClient::syncShadowUser($userApiData);

        if ($user->isSuspended()) {
            AuthLog::create([
                'user_id' => $user->id,
                'action' => 'login_suspended',
                'ip_address' => $request->ip(),
                'user_agent' => substr((string) $request->userAgent(), 0, 255),
            ]);

            $until = $user->suspended_until ? ' hingga ' . $user->suspended_until->format('d M Y H:i') : '';
            return response()->json([
                'status' => false,
                'message' => 'Akun Anda di Kreavana sedang ditangguhkan' . $until . '.',
                'reason' => $user->suspend_reason,
                'suspended_until' => $user->suspended_until?->toIso8601String(),
            ], 403);
        }

        if ($requiredRole && $user->role !== $requiredRole) {
            AuthLog::create([
                'user_id' => $user->id,
                'action' => 'login_forbidden',
                'ip_address' => $request->ip(),
                'user_agent' => substr((string) $request->userAgent(), 0, 255),
            ]);

            return response()->json([
                'status' => false,
                'message' => 'Forbidden',
            ], 403);
        }

        $usedRecoveryCode = (bool) ($proxyResult['data']['used_recovery_code'] ?? false);
        $remainingRecovery = (int) ($proxyResult['data']['recovery_codes_remaining'] ?? 0);

        $token = Auth::guard('api')->login($user);

        AuthLog::create([
            'user_id' => $user->id,
            'action' => $usedRecoveryCode ? 'login_mfa_recovery_code' : 'login_mfa_verified',
            'ip_address' => $request->ip(),
            'user_agent' => substr((string) $request->userAgent(), 0, 255),
        ]);

        $response = $this->respondWithToken($token, $user);
        $payload = $response->getData(true);
        $payload['message'] = $proxyResult['message'] ?? 'Verifikasi 2FA berhasil.';
        $payload['data']['used_recovery_code'] = $usedRecoveryCode;
        $payload['data']['recovery_codes_remaining'] = $remainingRecovery;
        if ($isNewSocialUser) {
            $payload['data']['is_new_user'] = true;
        }
        $response->setData($payload);

        return $response;
    }

    /**
     * Authenticated: Get current 2FA status & remaining recovery code count from IAM.
     */
    public function status(Request $request): JsonResponse
    {
        /** @var User $user */
        $user = Auth::guard('api')->user();

        if ($user->isInstitutionSubAccount()) {
            return response()->json([
                'status' => true,
                'data' => [
                    'two_factor_enabled' => false,
                    'supported' => false,
                    'reason' => 'Autentikasi 2FA dikelola pada akun utama Universal Identity.',
                    'recovery_codes_remaining' => 0,
                ],
            ]);
        }

        if (!UsersApiClient::isEnabled()) {
            return response()->json([
                'status' => false,
                'message' => 'Layanan autentikasi sedang tidak dapat dijangkau.',
            ], 503);
        }

        $res = UsersApiClient::mfaStatus($user);
        if (!$res['success']) {
            return response()->json([
                'status' => false,
                'message' => $res['message'] ?? 'Gagal memuat status keamanan 2FA.',
            ], $res['status'] ?? 503);
        }

        $enabled = (bool) ($res['data']['two_factor_enabled'] ?? false);
        if ($user->two_factor_enabled !== $enabled) {
            $user->update(['two_factor_enabled' => $enabled]);
        }

        return response()->json([
            'status' => true,
            'data' => array_merge($res['data'] ?? [], ['supported' => true]),
        ]);
    }

    /**
     * Authenticated: Begin TOTP 2FA setup (verifies current_password, returns otpauth:// URI + manual Base32 secret).
     */
    public function setup(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'current_password' => 'required|string|max:255',
        ], [
            'current_password.required' => 'Masukkan kata sandi akun Anda saat ini untuk melanjutkan.',
        ]);

        /** @var User $user */
        $user = Auth::guard('api')->user();

        if ($user->isInstitutionSubAccount()) {
            return response()->json([
                'status' => false,
                'message' => 'Sub-akun institusi tidak mendukung pengaturan 2FA mandiri.',
            ], 403);
        }

        if (!UsersApiClient::isEnabled()) {
            return response()->json([
                'status' => false,
                'message' => 'Layanan autentikasi sedang tidak dapat dijangkau.',
            ], 503);
        }

        $res = UsersApiClient::mfaSetup($user, (string) $validated['current_password']);
        if (!$res['success']) {
            return response()->json([
                'status' => false,
                'message' => $res['message'] ?? 'Gagal memulai pengaturan 2FA.',
                'error_code' => $res['error_code'] ?? null,
            ], $res['status'] ?? 422);
        }

        AuthLog::create([
            'user_id' => $user->id,
            'action' => 'mfa_setup_initiated',
            'ip_address' => $request->ip(),
            'user_agent' => substr((string) $request->userAgent(), 0, 255),
        ]);

        return response()->json([
            'status' => true,
            'message' => $res['message'] ?? 'Pindai kode QR atau masukkan kunci manual di aplikasi Authenticator Anda.',
            'data' => $res['data'],
        ]);
    }

    /**
     * Authenticated: Confirm 6-digit TOTP code to activate 2FA and return 8 single-use recovery codes once.
     */
    public function confirm(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'code' => 'required|string|regex:/^\s*\d{3}[\s\-]?\d{3}\s*$/',
        ], [
            'code.required' => 'Kode verifikasi 6 digit wajib diisi.',
            'code.regex' => 'Kode verifikasi harus berupa 6 digit angka dari aplikasi Authenticator.',
        ]);

        /** @var User $user */
        $user = Auth::guard('api')->user();

        if ($user->isInstitutionSubAccount()) {
            return response()->json([
                'status' => false,
                'message' => 'Sub-akun institusi tidak mendukung pengaturan 2FA mandiri.',
            ], 403);
        }

        if (!UsersApiClient::isEnabled()) {
            return response()->json([
                'status' => false,
                'message' => 'Layanan autentikasi sedang tidak dapat dijangkau.',
            ], 503);
        }

        $cleanCode = (string) preg_replace('/\D/', '', (string) $validated['code']);
        $res = UsersApiClient::mfaConfirm($user, $cleanCode);
        if (!$res['success']) {
            return response()->json([
                'status' => false,
                'message' => $res['message'] ?? 'Kode 6 digit tidak valid.',
                'error_code' => $res['error_code'] ?? null,
            ], $res['status'] ?? 422);
        }

        $user->update([
            'two_factor_enabled' => true,
            'two_factor_confirmed_at' => now(),
        ]);

        AuthLog::create([
            'user_id' => $user->id,
            'action' => 'mfa_enabled',
            'ip_address' => $request->ip(),
            'user_agent' => substr((string) $request->userAgent(), 0, 255),
        ]);

        return response()->json([
            'status' => true,
            'message' => $res['message'] ?? 'Autentikasi Dua Faktor (2FA) berhasil diaktifkan.',
            'data' => $res['data'],
        ]);
    }

    /**
     * Authenticated: Disable 2FA (requires current_password + valid TOTP or Recovery Code).
     */
    public function disable(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'current_password' => 'required|string|max:255',
            'code' => 'required|string|min:6|max:20',
        ], [
            'current_password.required' => 'Kata sandi saat ini wajib diisi.',
            'code.required' => 'Masukkan kode Authenticator atau kode pemulihan darurat.',
        ]);

        /** @var User $user */
        $user = Auth::guard('api')->user();

        if ($user->isInstitutionSubAccount()) {
            return response()->json([
                'status' => false,
                'message' => 'Sub-akun institusi tidak mendukung pengaturan 2FA mandiri.',
            ], 403);
        }

        if (!UsersApiClient::isEnabled()) {
            return response()->json([
                'status' => false,
                'message' => 'Layanan autentikasi sedang tidak dapat dijangkau.',
            ], 503);
        }

        $res = UsersApiClient::mfaDisable(
            $user,
            (string) $validated['current_password'],
            trim((string) $validated['code'])
        );

        if (!$res['success']) {
            return response()->json([
                'status' => false,
                'message' => $res['message'] ?? 'Gagal menonaktifkan 2FA.',
                'error_code' => $res['error_code'] ?? null,
            ], $res['status'] ?? 422);
        }

        $user->update([
            'two_factor_enabled' => false,
            'two_factor_confirmed_at' => null,
        ]);

        AuthLog::create([
            'user_id' => $user->id,
            'action' => 'mfa_disabled',
            'ip_address' => $request->ip(),
            'user_agent' => substr((string) $request->userAgent(), 0, 255),
        ]);

        return response()->json([
            'status' => true,
            'message' => $res['message'] ?? 'Autentikasi Dua Faktor (2FA) berhasil dinonaktifkan.',
            'data' => [
                'two_factor_enabled' => false,
            ],
        ]);
    }

    /**
     * Authenticated: Regenerate 8 emergency recovery codes (requires current_password + 6-digit TOTP code).
     */
    public function regenerateRecoveryCodes(Request $request): JsonResponse
    {
        $validated = $request->validate([
            'current_password' => 'required|string|max:255',
            'code' => 'required|string|regex:/^\s*\d{3}[\s\-]?\d{3}\s*$/',
        ], [
            'current_password.required' => 'Kata sandi saat ini wajib diisi.',
            'code.required' => 'Kode 6 digit Authenticator wajib diisi.',
            'code.regex' => 'Masukkan kode 6 digit angka dari aplikasi Authenticator Anda.',
        ]);

        /** @var User $user */
        $user = Auth::guard('api')->user();

        if ($user->isInstitutionSubAccount()) {
            return response()->json([
                'status' => false,
                'message' => 'Sub-akun institusi tidak mendukung pengaturan 2FA mandiri.',
            ], 403);
        }

        if (!UsersApiClient::isEnabled()) {
            return response()->json([
                'status' => false,
                'message' => 'Layanan autentikasi sedang tidak dapat dijangkau.',
            ], 503);
        }

        $cleanCode = (string) preg_replace('/\D/', '', (string) $validated['code']);
        $res = UsersApiClient::mfaRegenerateRecoveryCodes(
            $user,
            (string) $validated['current_password'],
            $cleanCode
        );

        if (!$res['success']) {
            return response()->json([
                'status' => false,
                'message' => $res['message'] ?? 'Gagal membuat ulang kode pemulihan.',
                'error_code' => $res['error_code'] ?? null,
            ], $res['status'] ?? 422);
        }

        AuthLog::create([
            'user_id' => $user->id,
            'action' => 'mfa_recovery_codes_regenerated',
            'ip_address' => $request->ip(),
            'user_agent' => substr((string) $request->userAgent(), 0, 255),
        ]);

        return response()->json([
            'status' => true,
            'message' => $res['message'] ?? 'Kode pemulihan darurat berhasil diperbarui.',
            'data' => $res['data'],
        ]);
    }
}
