<?php

namespace Tests\Feature;

use App\Enums\RoleType;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

class TurnstileSecurityTest extends TestCase
{
    use RefreshDatabase;

    private function enableTurnstile(): void
    {
        Config::set('turnstile.enabled', true);
        Config::set('turnstile.site_key', '0x4AAAAAA_PUBLIC_TEST_SITE_KEY');
        Config::set('turnstile.secret_key', '0x4AAAAAA_PRIVATE_TEST_SECRET_KEY');
        Config::set('turnstile.allowed_hostnames', ['dev.kreavana.com', 'localhost']);
        Config::set('turnstile.firebase_project_number', '1093327579845');
    }

    public function test_public_module_statuses_exposes_site_key_only_and_never_leaks_secret_key(): void
    {
        $this->enableTurnstile();

        $res = $this->getJson('/api/system/module-statuses');
        $res->assertOk()
            ->assertJsonPath('data.turnstile_enabled', true)
            ->assertJsonPath('data.turnstile_site_key', '0x4AAAAAA_PUBLIC_TEST_SITE_KEY')
            ->assertJsonMissingPath('data.turnstile_secret_key');

        $this->assertStringNotContainsString('0x4AAAAAA_PRIVATE_TEST_SECRET_KEY', $res->getContent());
    }

    public function test_login_blocks_missing_turnstile_token_when_enabled(): void
    {
        $this->enableTurnstile();

        $res = $this->postJson('/api/auth/login', [
            'email' => 'victim@kreavana.id',
            'password' => 'SecretPass123!',
        ]);

        $res->assertStatus(422)
            ->assertJsonPath('error_code', 'turnstile_verification_failed')
            ->assertJsonPath('reason', 'missing_token');
    }

    public function test_valid_turnstile_token_succeeds_once_and_blocks_replay_attack(): void
    {
        $this->enableTurnstile();

        User::factory()->create([
            'name' => 'Turnstile User',
            'username' => 'turnstile_user',
            'email' => 'turnstile_user@kreavana.id',
            'role' => RoleType::User,
        ]);

        Http::fake([
            'https://challenges.cloudflare.com/turnstile/v0/siteverify' => Http::response([
                'success' => true,
                'hostname' => 'dev.kreavana.com',
                'action' => 'login',
                'challenge_ts' => now()->toIso8601String(),
            ], 200),
            '*/api/v1/auth/login' => Http::response([
                'status' => true,
                'data' => [
                    'user' => [
                        'id' => 'iam-turnstile-1',
                        'username' => 'turnstile_user',
                        'email' => 'turnstile_user@kreavana.id',
                        'full_name' => 'Turnstile User',
                        'is_email_verified' => true,
                    ],
                    'tokens' => [
                        'access_token' => 'iam_access_tok',
                        'refresh_token' => 'iam_refresh_tok',
                    ],
                ],
            ], 200),
        ]);

        $token = '0.valid_single_use_turnstile_token_abc123456789';

        // 1st attempt passes Turnstile & logs in cleanly
        $first = $this->postJson('/api/auth/login', [
            'email' => 'turnstile_user@kreavana.id',
            'password' => 'SecretPass123!',
            'cf_turnstile_token' => $token,
        ]);
        $first->assertOk()->assertJsonPath('status', true);

        // 2nd attempt replaying the exact same token MUST be blocked immediately
        $replay = $this->postJson('/api/auth/login', [
            'email' => 'turnstile_user@kreavana.id',
            'password' => 'SecretPass123!',
            'cf_turnstile_token' => $token,
        ]);
        $replay->assertStatus(422)
            ->assertJsonPath('error_code', 'turnstile_verification_failed')
            ->assertJsonPath('reason', 'token_replayed');
    }

    public function test_hostname_mismatch_and_cross_action_replay_are_strictly_blocked(): void
    {
        $this->enableTurnstile();

        Http::fakeSequence('https://challenges.cloudflare.com/turnstile/v0/siteverify')
            ->push([
                'success' => true,
                'hostname' => 'evil-attacker-domain.example',
                'action' => 'login',
                'challenge_ts' => now()->toIso8601String(),
            ], 200)
            ->push([
                'success' => true,
                'hostname' => 'dev.kreavana.com',
                'action' => 'register', // solved on /register, replayed onto /login!
                'challenge_ts' => now()->toIso8601String(),
            ], 200);

        // 1. Unauthorized hostname -> blocked
        $badHost = $this->postJson('/api/auth/login', [
            'email' => 'victim@kreavana.id',
            'password' => 'SecretPass123!',
            'cf_turnstile_token' => '0.token_from_unauthorized_hostname_12345',
        ]);
        $badHost->assertStatus(422)
            ->assertJsonPath('reason', 'hostname_mismatch');

        // 2. Wrong action ('register' used on 'login') -> blocked
        $badAction = $this->postJson('/api/auth/login', [
            'email' => 'victim@kreavana.id',
            'password' => 'SecretPass123!',
            'cf_turnstile_token' => '0.token_from_register_form_replayed_12345',
        ]);
        $badAction->assertStatus(422)
            ->assertJsonPath('reason', 'action_mismatch');
    }

    public function test_cloudflare_outage_fails_closed_with_503(): void
    {
        $this->enableTurnstile();

        Http::fake([
            'https://challenges.cloudflare.com/turnstile/v0/siteverify' => fn () => throw new \RuntimeException('Connection timed out'),
        ]);

        $res = $this->postJson('/api/auth/forgot-password', [
            'email' => 'victim@kreavana.id',
            'cf_turnstile_token' => '0.token_when_cloudflare_unreachable_12345',
        ]);

        $res->assertStatus(503)
            ->assertJsonPath('error_code', 'turnstile_verification_failed')
            ->assertJsonPath('reason', 'provider_unreachable');
    }

    public function test_mobile_rs256_firebase_app_check_jwt_is_verified_and_forged_jwt_is_rejected(): void
    {
        $this->enableTurnstile();
        Cache::forget('firebase:appcheck:jwks:v1');

        $keyPair = openssl_pkey_get_private((string) file_get_contents(storage_path('jwt-private.pem')));
        $this->assertNotFalse($keyPair);
        $details = openssl_pkey_get_details($keyPair);
        $nB64 = rtrim(strtr(base64_encode($details['rsa']['n']), '+/', '-_'), '=');
        $eB64 = rtrim(strtr(base64_encode($details['rsa']['e']), '+/', '-_'), '=');

        User::factory()->create([
            'name' => 'Mobile App User',
            'username' => 'mobile_user',
            'email' => 'mobile_user@kreavana.id',
            'role' => RoleType::User,
        ]);

        Http::fake([
            'https://firebaseappcheck.googleapis.com/v1/jwks' => Http::response([
                'keys' => [[
                    'kty' => 'RSA',
                    'alg' => 'RS256',
                    'use' => 'sig',
                    'kid' => 'google-appcheck-kid-1',
                    'n' => $nB64,
                    'e' => $eB64,
                ]],
            ], 200),
            '*/api/v1/auth/login' => Http::response([
                'status' => true,
                'data' => [
                    'user' => [
                        'id' => 'iam-mobile-1',
                        'username' => 'mobile_user',
                        'email' => 'mobile_user@kreavana.id',
                        'full_name' => 'Mobile App User',
                        'is_email_verified' => true,
                    ],
                    'tokens' => [
                        'access_token' => 'mobile_access_tok',
                        'refresh_token' => 'mobile_refresh_tok',
                    ],
                ],
            ], 200),
        ]);

        $headerB64 = rtrim(strtr(base64_encode(json_encode([
            'alg' => 'RS256',
            'typ' => 'JWT',
            'kid' => 'google-appcheck-kid-1',
        ])), '+/', '-_'), '=');

        $payloadB64 = rtrim(strtr(base64_encode(json_encode([
            'iss' => 'https://firebaseappcheck.googleapis.com/1093327579845',
            'aud' => ['projects/1093327579845'],
            'sub' => '1:1093327579845:android:f1d7be7d7974a1aa709eac',
            'iat' => time() - 5,
            'exp' => time() + 1800,
        ])), '+/', '-_'), '=');

        $signingInput = $headerB64 . '.' . $payloadB64;
        openssl_sign($signingInput, $signature, $keyPair, OPENSSL_ALGO_SHA256);
        $sigB64 = rtrim(strtr(base64_encode($signature), '+/', '-_'), '=');
        $validAppCheckJwt = $signingInput . '.' . $sigB64;

        // 1. Forged signature MUST be rejected
        $forgedJwt = $signingInput . '.' . rtrim(strtr(base64_encode(random_bytes(256)), '+/', '-_'), '=');
        $this->withHeaders(['X-Firebase-AppCheck' => $forgedJwt])
            ->postJson('/api/auth/login', [
                'email' => 'mobile_user@kreavana.id',
                'password' => 'SecretPass123!',
            ])
            ->assertStatus(422)
            ->assertJsonPath('reason', 'invalid_signature');

        // 2. Genuine RS256 Google App Check JWT passes cleanly
        $this->withHeaders(['X-Firebase-AppCheck' => $validAppCheckJwt])
            ->postJson('/api/auth/login', [
                'email' => 'mobile_user@kreavana.id',
                'password' => 'SecretPass123!',
            ])
            ->assertOk()
            ->assertJsonPath('status', true);
    }
}
