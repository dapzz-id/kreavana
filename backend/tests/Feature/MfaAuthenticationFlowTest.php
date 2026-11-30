<?php

namespace Tests\Feature;

use App\Enums\RoleType;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class MfaAuthenticationFlowTest extends TestCase
{
    use RefreshDatabase;

    public function test_login_with_2fa_enabled_issues_encrypted_challenge_without_jwt_and_completes_on_verify(): void
    {
        User::factory()->create([
            'name' => 'Creator Secure',
            'username' => 'creator_secure',
            'email' => 'creator_secure@kreavana.id',
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
            'two_factor_enabled' => true,
        ]);

        Http::fake([
            '*/api/v1/auth/login' => Http::response([
                'status' => true,
                'requires_2fa' => true,
                'message' => 'Masukkan kode 6 digit dari aplikasi Authenticator Anda untuk melanjutkan.',
                'data' => [
                    'requires_2fa' => true,
                    'mfa_token' => str_repeat('a', 64),
                    'expires_in' => 300,
                    'masked_email' => 'cr************@kreavana.id',
                    'user' => [
                        'id' => 'iam-uuid-creator',
                        'username' => 'creator_secure',
                        'email' => 'creator_secure@kreavana.id',
                        'two_factor_enabled' => true,
                    ],
                ],
            ], 200),
            '*/api/v1/auth/mfa/verify' => Http::response([
                'status' => true,
                'message' => 'Verifikasi 2FA berhasil.',
                'data' => [
                    'used_recovery_code' => false,
                    'recovery_codes_remaining' => 8,
                    'user' => [
                        'id' => 'iam-uuid-creator',
                        'username' => 'creator_secure',
                        'email' => 'creator_secure@kreavana.id',
                        'full_name' => 'Creator Secure',
                        'is_email_verified' => true,
                        'two_factor_enabled' => true,
                    ],
                    'tokens' => [
                        'access_token' => 'iam_access_token_dummy',
                        'refresh_token' => 'iam_refresh_token_dummy',
                    ],
                ],
            ], 200),
        ]);

        // Step 1: Login returns requires_2fa=true and NO access_token
        $loginRes = $this->postJson('/api/auth/login', [
            'email' => 'creator_secure@kreavana.id',
            'password' => 'SecretPass123!',
        ]);

        $loginRes->assertOk()
            ->assertJsonPath('status', true)
            ->assertJsonPath('requires_2fa', true)
            ->assertJsonPath('data.requires_2fa', true)
            ->assertJsonMissingPath('data.access_token');

        $encryptedEnvelope = (string) $loginRes->json('data.mfa_token');
        $this->assertNotEmpty($encryptedEnvelope);
        $this->assertNotSame(str_repeat('a', 64), $encryptedEnvelope);

        // Tampered envelope MUST fail with 401 invalid_challenge
        $this->postJson('/api/auth/mfa/verify', [
            'mfa_token' => $encryptedEnvelope . 'tampered',
            'code' => '123456',
        ])->assertStatus(401)
            ->assertJsonPath('error_code', 'invalid_challenge');

        // Step 2: Valid encrypted envelope + 6-digit code issues BFF JWT & sets two_factor_enabled=true
        $verifyRes = $this->withHeaders(['X-Client-Type' => 'mobile'])
            ->postJson('/api/auth/mfa/verify', [
                'mfa_token' => $encryptedEnvelope,
                'code' => '123456',
            ]);

        $verifyRes->assertOk()
            ->assertJsonPath('status', true)
            ->assertJsonPath('data.user.two_factor_enabled', true)
            ->assertJsonPath('data.used_recovery_code', false)
            ->assertJsonPath('data.recovery_codes_remaining', 8)
            ->assertJsonStructure(['data' => ['access_token', 'refresh_token', 'user']]);
    }

    public function test_admin_login_mfa_challenge_preserves_role_guard_and_blocks_non_admin_escalation(): void
    {
        User::factory()->create([
            'name' => 'Regular User',
            'username' => 'regular_mfa',
            'email' => 'regular_mfa@kreavana.id',
            'role' => RoleType::User,
            'two_factor_enabled' => true,
        ]);

        Http::fake([
            '*/api/v1/auth/login' => Http::response([
                'status' => true,
                'requires_2fa' => true,
                'data' => [
                    'requires_2fa' => true,
                    'mfa_token' => str_repeat('b', 64),
                    'expires_in' => 300,
                    'masked_email' => 're*********@kreavana.id',
                ],
            ], 200),
            '*/api/v1/auth/mfa/verify' => Http::response([
                'status' => true,
                'data' => [
                    'used_recovery_code' => false,
                    'recovery_codes_remaining' => 8,
                    'user' => [
                        'id' => 'iam-uuid-regular',
                        'username' => 'regular_mfa',
                        'email' => 'regular_mfa@kreavana.id',
                        'full_name' => 'Regular User',
                        'is_email_verified' => true,
                        'two_factor_enabled' => true,
                    ],
                ],
            ], 200),
        ]);

        // Non-admin hits /api/auth/admin/login -> gets challenge bound to required_role=admin
        $challengeRes = $this->postJson('/api/auth/admin/login', [
            'email' => 'regular_mfa@kreavana.id',
            'password' => 'SecretPass123!',
        ]);
        $challengeRes->assertOk()->assertJsonPath('requires_2fa', true);

        $envelope = (string) $challengeRes->json('data.mfa_token');

        // Completing MFA challenge for adminLogin as RoleType::User MUST return 403 Forbidden!
        $this->postJson('/api/auth/mfa/verify', [
            'mfa_token' => $envelope,
            'code' => '654321',
        ])->assertStatus(403)
            ->assertJsonMissingPath('data.access_token');
    }

    public function test_authenticated_mfa_setup_confirm_status_recovery_and_disable_endpoints(): void
    {
        $user = User::factory()->create([
            'name' => 'Security Tester',
            'username' => 'sec_tester',
            'email' => 'sec_tester@kreavana.id',
            'role' => RoleType::User,
            'two_factor_enabled' => false,
        ]);

        Http::fake([
            '*/api/internal/v1/mfa/setup' => Http::response([
                'status' => true,
                'data' => [
                    'secret' => 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP',
                    'formatted_secret' => 'JBSW Y3DP EHPK 3PXP JBSW Y3DP EHPK 3PXP',
                    'otpauth_uri' => 'otpauth://totp/Kreavana:sec_tester%40kreavana.id?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=Kreavana&algorithm=SHA1&digits=6&period=30',
                    'issuer' => 'Kreavana',
                    'account' => 'sec_tester@kreavana.id',
                    'digits' => 6,
                    'period' => 30,
                ],
            ], 200),
            '*/api/internal/v1/mfa/confirm' => Http::response([
                'status' => true,
                'data' => [
                    'two_factor_enabled' => true,
                    'confirmed_at' => now()->toIso8601String(),
                    'recovery_codes' => [
                        'ABCD-EFGH', 'JKLM-NPQR', 'STUV-WXYZ', '2345-6789',
                        'BCDE-FGHJ', 'KLMN-PQRS', 'TUVW-XYZ2', '3456-789A',
                    ],
                ],
            ], 200),
            '*/api/internal/v1/mfa/status' => Http::response([
                'status' => true,
                'data' => [
                    'two_factor_enabled' => true,
                    'two_factor_type' => 'totp',
                    'confirmed_at' => now()->toIso8601String(),
                    'recovery_codes_remaining' => 8,
                ],
            ], 200),
            '*/api/internal/v1/mfa/disable' => Http::response([
                'status' => true,
                'data' => [
                    'two_factor_enabled' => false,
                ],
            ], 200),
        ]);

        // Unauthenticated requests to MFA management endpoints MUST return 401
        $this->getJson('/api/auth/mfa/status')->assertStatus(401);

        // Setup
        $this->actingAsApi($user)
            ->postJson('/api/auth/mfa/setup', ['current_password' => 'MyPass123!'])
            ->assertOk()
            ->assertJsonPath('data.issuer', 'Kreavana')
            ->assertJsonPath('data.secret', 'JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP');

        // Confirm -> updates local shadow user two_factor_enabled = true
        $this->actingAsApi($user)
            ->postJson('/api/auth/mfa/confirm', ['code' => '123 456'])
            ->assertOk()
            ->assertJsonPath('data.two_factor_enabled', true)
            ->assertJsonCount(8, 'data.recovery_codes');

        $this->assertTrue($user->fresh()->two_factor_enabled);

        // Status
        $this->actingAsApi($user->fresh())
            ->getJson('/api/auth/mfa/status')
            ->assertOk()
            ->assertJsonPath('data.two_factor_enabled', true)
            ->assertJsonPath('data.recovery_codes_remaining', 8);

        // Disable -> updates local shadow user two_factor_enabled = false
        $this->actingAsApi($user->fresh())
            ->postJson('/api/auth/mfa/disable', [
                'current_password' => 'MyPass123!',
                'code' => '123456',
            ])
            ->assertOk()
            ->assertJsonPath('data.two_factor_enabled', false);

        $this->assertFalse($user->fresh()->two_factor_enabled);
    }
}
