<?php

namespace Tests\Feature;

use App\Models\ClientApp;
use App\Models\User;
use App\Models\UserCredential;
use App\Services\TotpService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;
use Tests\TestCase;

class MfaTotpSecurityTest extends TestCase
{
    use RefreshDatabase;

    private string $clientSecret = 'testing_users_api_s2s_hmac_secret_64chars_not_for_production_0001';

    protected function setUp(): void
    {
        parent::setUp();

        ClientApp::create([
            'client_id' => 'kreavana_app',
            'client_name' => 'Kreavana Test App',
            'client_secret' => $this->clientSecret,
            'allowed_scopes' => ['openid', 'profile', 'email', 'phone', 'kyc'],
            'is_active' => true,
        ]);
    }

    private function signedHeaders(array $payload = [], ?string $secretOverride = null): array
    {
        $clientId = 'kreavana_app';
        $secret = $secretOverride ?? $this->clientSecret;
        $timestamp = (string) time();
        $rawBody = !empty($payload) ? json_encode($payload, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE) : '';
        $signature = hash_hmac('sha256', $clientId . '.' . $timestamp . '.' . $rawBody, $secret);

        return [
            'Accept' => 'application/json',
            'X-Client-Id' => $clientId,
            'X-Timestamp' => $timestamp,
            'X-Correlation-Id' => (string) Str::uuid(),
            'X-Signature' => $signature,
        ];
    }

    private function createVerifiedUser(string $email = 'mfauser@kreavana.id', string $password = 'StrongPass#2026'): User
    {
        $user = User::create([
            'username' => explode('@', $email)[0],
            'email' => $email,
            'full_name' => 'MFA Security User',
            'display_name' => 'MFA User',
            'locale' => 'id',
            'timezone' => 'Asia/Jakarta',
        ]);

        UserCredential::create([
            'user_id' => $user->id,
            'password_hash' => Hash::make($password),
            'is_email_verified' => true,
            'email_verified_at' => now(),
            'password_changed_at' => now(),
        ]);

        return $user;
    }

    public function test_full_totp_enrollment_anti_replay_recovery_code_and_step_up_disable_flow(): void
    {
        $user = $this->createVerifiedUser();
        $totp = app(TotpService::class);
        $now = intdiv(time(), 30) * 30;

        // 1. Unsigned internal MFA call must fail closed (401)
        $this->postJson('/api/internal/v1/mfa/setup', [
            'email' => $user->email,
            'current_password' => 'StrongPass#2026',
        ])->assertStatus(401);

        // 2. Wrong password during setup is rejected
        $badSetupPayload = [
            'email' => $user->email,
            'current_password' => 'WrongPassword!',
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($badSetupPayload))
            ->postJson('/api/internal/v1/mfa/setup', $badSetupPayload)
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'invalid_password');

        // 3. Valid setup returns otpauth:// URI & formatted manual key, but does NOT lock account yet
        $setupPayload = [
            'email' => $user->email,
            'current_password' => 'StrongPass#2026',
        ];
        $this->flushHeaders();
        $setupRes = $this->withHeaders($this->signedHeaders($setupPayload))
            ->postJson('/api/internal/v1/mfa/setup', $setupPayload);

        $setupRes->assertOk()
            ->assertJsonPath('status', true)
            ->assertJsonPath('data.issuer', 'Kreavana')
            ->assertJsonPath('data.digits', 6)
            ->assertJsonPath('data.period', 30);

        $secret = (string) $setupRes->json('data.secret');
        $formattedSecret = (string) $setupRes->json('data.formatted_secret');
        $otpauthUri = (string) $setupRes->json('data.otpauth_uri');

        $this->assertSame(32, strlen($secret));
        $this->assertStringContainsString(' ', $formattedSecret);
        $this->assertStringStartsWith('otpauth://totp/Kreavana:', $otpauthUri);
        $this->assertStringContainsString('secret=' . $secret, $otpauthUri);

        // Unconfirmed setup MUST NOT force 2FA on login (prevents accidental lockout)
        $loginPayload = [
            'identifier' => $user->email,
            'password' => 'StrongPass#2026',
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($loginPayload))
            ->postJson('/api/v1/auth/login', $loginPayload)
            ->assertOk()
            ->assertJsonMissing(['requires_2fa' => true])
            ->assertJsonStructure(['data' => ['tokens' => ['access_token']]]);

        // 4. Confirm setup with live 6-digit TOTP code -> activates 2FA & returns 8 recovery codes
        $slice1 = intdiv($now, 30);
        $validCode1 = $totp->generateCodeAtSlice($secret, $slice1);
        $this->travelTo(\Carbon\Carbon::createFromTimestamp($now));

        $confirmPayload = [
            'email' => $user->email,
            'code' => $validCode1,
        ];
        $this->flushHeaders();
        $confirmRes = $this->withHeaders($this->signedHeaders($confirmPayload))
            ->postJson('/api/internal/v1/mfa/confirm', $confirmPayload);

        $confirmRes->assertOk()
            ->assertJsonPath('data.two_factor_enabled', true);

        $recoveryCodes = $confirmRes->json('data.recovery_codes');
        $this->assertIsArray($recoveryCodes);
        $this->assertCount(8, $recoveryCodes);

        // Verify secret at rest is encrypted, not plaintext
        $cred = $user->credential()->first();
        $this->assertTrue($cred->two_factor_enabled);
        $this->assertNotSame($secret, $cred->two_factor_secret);
        $this->assertSame($secret, $totp->decryptSecret($cred->two_factor_secret));

        // 5. Login now with 2FA enabled MUST NOT issue tokens prematurely
        $this->flushHeaders();
        $challengeLoginRes = $this->withHeaders($this->signedHeaders($loginPayload))
            ->postJson('/api/v1/auth/login', $loginPayload);

        $challengeLoginRes->assertOk()
            ->assertJsonPath('requires_2fa', true)
            ->assertJsonMissingPath('data.tokens');

        $mfaToken1 = (string) $challengeLoginRes->json('data.mfa_token');
        $this->assertSame(64, strlen($mfaToken1));

        // 6. Anti-Replay (RFC 6238 §5.2): reusing the EXACT same slice code from confirm MUST be rejected!
        $replayVerifyPayload = [
            'mfa_token' => $mfaToken1,
            'code' => $validCode1,
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($replayVerifyPayload))
            ->postJson('/api/v1/auth/mfa/verify', $replayVerifyPayload)
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'invalid_mfa_code');

        // 7. Advance 30s to next TOTP window -> verification succeeds & issues JWT
        $nowNextSlice = $now + 30;
        $this->travelTo(\Carbon\Carbon::createFromTimestamp($nowNextSlice));
        $validCode2 = $totp->generateCodeAtSlice($secret, intdiv($nowNextSlice, 30));

        $verifyPayload = [
            'mfa_token' => $mfaToken1,
            'code' => $validCode2,
        ];
        $this->flushHeaders();
        $verifiedRes = $this->withHeaders($this->signedHeaders($verifyPayload))
            ->postJson('/api/v1/auth/mfa/verify', $verifyPayload);

        $verifiedRes->assertOk()
            ->assertJsonPath('data.user.two_factor_enabled', true)
            ->assertJsonPath('data.used_recovery_code', false)
            ->assertJsonStructure(['data' => ['tokens' => ['access_token', 'refresh_token']]]);

        // Replaying consumed mfa_token MUST fail with 401
        $nowThirdSlice = $now + 60;
        $this->travelTo(\Carbon\Carbon::createFromTimestamp($nowThirdSlice));
        $validCode3 = $totp->generateCodeAtSlice($secret, intdiv($nowThirdSlice, 30));
        $consumedReplay = [
            'mfa_token' => $mfaToken1,
            'code' => $validCode3,
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($consumedReplay))
            ->postJson('/api/v1/auth/mfa/verify', $consumedReplay)
            ->assertStatus(401);

        // 8. Emergency single-use Recovery Code login works once and decrements remaining count to 7
        $this->flushHeaders();
        $mfaToken2 = (string) $this->withHeaders($this->signedHeaders($loginPayload))
            ->postJson('/api/v1/auth/login', $loginPayload)
            ->json('data.mfa_token');

        $firstRecovery = (string) $recoveryCodes[0];
        $recoveryLoginPayload = [
            'mfa_token' => $mfaToken2,
            'code' => strtolower($firstRecovery), // case-insensitive normalization check
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($recoveryLoginPayload))
            ->postJson('/api/v1/auth/mfa/verify', $recoveryLoginPayload)
            ->assertOk()
            ->assertJsonPath('data.used_recovery_code', true)
            ->assertJsonPath('data.recovery_codes_remaining', 7);

        // Reusing the SAME recovery code on a third challenge MUST be rejected!
        $this->flushHeaders();
        $mfaToken3 = (string) $this->withHeaders($this->signedHeaders($loginPayload))
            ->postJson('/api/v1/auth/login', $loginPayload)
            ->json('data.mfa_token');

        $reuseRecoveryPayload = [
            'mfa_token' => $mfaToken3,
            'code' => $firstRecovery,
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($reuseRecoveryPayload))
            ->postJson('/api/v1/auth/mfa/verify', $reuseRecoveryPayload)
            ->assertStatus(422)
            ->assertJsonPath('error_code', 'invalid_mfa_code');

        // 9. Internal Change Password works cleanly even when 2FA is active
        $pwdPayload = [
            'email' => $user->email,
            'current_password' => 'StrongPass#2026',
            'new_password' => 'NewUltraPass#2027',
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($pwdPayload))
            ->postJson('/api/internal/v1/users/change-password', $pwdPayload)
            ->assertOk()
            ->assertJsonPath('status', true);

        // 10. Step-Up Disable 2FA requires updated password + valid TOTP or remaining recovery code
        $disablePayload = [
            'email' => $user->email,
            'current_password' => 'NewUltraPass#2027',
            'code' => (string) $recoveryCodes[1],
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($disablePayload))
            ->postJson('/api/internal/v1/mfa/disable', $disablePayload)
            ->assertOk()
            ->assertJsonPath('data.two_factor_enabled', false);

        $this->assertFalse($user->credential()->first()->two_factor_enabled);
    }

    public function test_challenge_auto_invalidates_after_five_wrong_codes(): void
    {
        $user = $this->createVerifiedUser('brutetest@kreavana.id', 'StrongPass#2026');
        $totp = app(TotpService::class);
        $secret = $totp->generateSecret();

        $user->credential->update([
            'two_factor_enabled' => true,
            'two_factor_type' => 'totp',
            'two_factor_secret' => $totp->encryptSecret($secret),
            'two_factor_confirmed_at' => now(),
        ]);

        $loginPayload = [
            'identifier' => $user->email,
            'password' => 'StrongPass#2026',
        ];
        $this->flushHeaders();
        $mfaToken = (string) $this->withHeaders($this->signedHeaders($loginPayload))
            ->postJson('/api/v1/auth/login', $loginPayload)
            ->json('data.mfa_token');

        for ($i = 1; $i <= 5; $i++) {
            $badPayload = [
                'mfa_token' => $mfaToken,
                'code' => '000000',
            ];
            $this->flushHeaders();
            $res = $this->withHeaders($this->signedHeaders($badPayload))
                ->postJson('/api/v1/auth/mfa/verify', $badPayload);

            if ($i < 5) {
                $res->assertStatus(422)->assertJsonPath('error_code', 'invalid_mfa_code');
            } else {
                $res->assertStatus(429)->assertJsonPath('error_code', 'challenge_attempts_exceeded');
            }
        }

        // Even a valid code on that burned challenge token must now return 401
        $validCode = $totp->generateCodeAtSlice($secret, intdiv(now()->getTimestamp(), 30));
        $afterBurnPayload = [
            'mfa_token' => $mfaToken,
            'code' => $validCode,
        ];
        $this->flushHeaders();
        $this->withHeaders($this->signedHeaders($afterBurnPayload))
            ->postJson('/api/v1/auth/mfa/verify', $afterBurnPayload)
            ->assertStatus(401);
    }

    public function test_client_app_seeder_syncs_both_kreavana_app_and_custom_default_client_id_secrets(): void
    {
        ClientApp::where('client_id', 'kreavana_app')->update([
            'client_secret' => str_repeat('0', 64),
        ]);

        config([
            'services.iam_clients.default_client_id' => 'kreavana_dev_app',
            'services.iam_clients.kreavana_secret' => $this->clientSecret,
        ]);

        app(\Database\Seeders\ClientAppSeeder::class)->run();

        $this->assertSame(
            $this->clientSecret,
            ClientApp::where('client_id', 'kreavana_app')->value('client_secret')
        );
        $this->assertSame(
            $this->clientSecret,
            ClientApp::where('client_id', 'kreavana_dev_app')->value('client_secret')
        );
    }
}
