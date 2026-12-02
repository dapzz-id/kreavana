<?php

namespace Tests\Feature;

use App\Listeners\FlushOctaneAuthState;
use App\Models\ClientApp;
use App\Models\User;
use App\Models\UserCredential;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;
use Laravel\Octane\Events\RequestReceived;
use Laravel\Octane\Events\RequestTerminated;
use Laravel\Octane\Events\TaskReceived;
use Laravel\Octane\Events\TickReceived;
use Symfony\Component\HttpFoundation\Response;
use Tests\TestCase;
use Tymon\JWTAuth\Facades\JWTAuth;

class OctaneStateIsolationTest extends TestCase
{
    use RefreshDatabase;

    private string $clientSecret = 'testing_users_api_octane_s2s_secret_64chars_not_for_prod_000001';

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

    private function signedHeaders(): array
    {
        $clientId = 'kreavana_app';
        $timestamp = (string) time();
        $signature = hash_hmac('sha256', $clientId . '.' . $timestamp . '.', $this->clientSecret);

        return [
            'Accept' => 'application/json',
            'X-Client-Id' => $clientId,
            'X-Timestamp' => $timestamp,
            'X-Correlation-Id' => (string) Str::uuid(),
            'X-Signature' => $signature,
        ];
    }

    private function createIamUser(string $email): User
    {
        $user = User::create([
            'username' => explode('@', $email)[0],
            'email' => $email,
            'full_name' => 'Octane IAM User ' . explode('@', $email)[0],
            'display_name' => explode('@', $email)[0],
            'locale' => 'id',
            'timezone' => 'Asia/Jakarta',
            'is_active' => true,
            'is_suspended' => false,
        ]);

        UserCredential::create([
            'user_id' => $user->id,
            'password_hash' => Hash::make('StrongPass#2026'),
            'is_email_verified' => true,
            'email_verified_at' => now(),
            'password_changed_at' => now(),
        ]);

        return $user;
    }

    public function test_octane_configuration_flushes_all_stateful_jwt_bindings_and_registers_security_listeners(): void
    {
        $flush = config('octane.flush', []);

        foreach ([
            'tymon.jwt',
            'tymon.jwt.auth',
            'tymon.jwt.parser',
            'tymon.jwt.provider.auth',
            'tymon.jwt.claim.factory',
            'tymon.jwt.payload.factory',
        ] as $binding) {
            $this->assertContains($binding, $flush, "Missing stateful JWT binding [{$binding}] in octane.flush");
        }

        $listeners = config('octane.listeners', []);
        $this->assertContains(FlushOctaneAuthState::class, $listeners[RequestReceived::class] ?? []);
        $this->assertContains(FlushOctaneAuthState::class, $listeners[RequestTerminated::class] ?? []);
        $this->assertContains(FlushOctaneAuthState::class, $listeners[TaskReceived::class] ?? []);
        $this->assertContains(FlushOctaneAuthState::class, $listeners[TickReceived::class] ?? []);
    }

    public function test_sequential_iam_requests_never_bleed_jwt_tokens_across_users_or_guests(): void
    {
        $userA = $this->createIamUser('iam_alice@kreavana.id');
        $userB = $this->createIamUser('iam_bob@kreavana.id');

        $tokenA = JWTAuth::fromUser($userA);
        $tokenB = JWTAuth::fromUser($userB);

        // Request 1: User A hits /api/v1/auth/me
        $resA = $this->get('/api/v1/auth/me', array_merge($this->signedHeaders(), [
            'Authorization' => 'Bearer ' . $tokenA,
        ]));

        $resA->assertOk()
            ->assertJsonPath('data.id', $userA->id)
            ->assertJsonPath('data.email', 'iam_alice@kreavana.id');

        // Post-request invariant: singleton JWT state MUST be wiped
        $this->assertNull(app('tymon.jwt')->getToken());
        $this->assertNull(app('tymon.jwt.auth')->getToken());

        // Request 2 (SAME worker): Unauthenticated request with NO Authorization header MUST return 401
        $this->flushHeaders();
        $resGuest = $this->get('/api/v1/auth/me', $this->signedHeaders());

        $resGuest->assertStatus(401)
            ->assertJsonPath('error_code', 'TOKEN_MISSING');

        // Request 3 (SAME worker): User B hits /api/v1/auth/me -> MUST resolve User B, never User A
        $resB = $this->get('/api/v1/auth/me', array_merge($this->signedHeaders(), [
            'Authorization' => 'Bearer ' . $tokenB,
        ]));

        $resB->assertOk()
            ->assertJsonPath('data.id', $userB->id)
            ->assertJsonPath('data.email', 'iam_bob@kreavana.id');
    }

    public function test_flush_octane_auth_state_listener_scrubs_iam_sandbox_and_app_containers(): void
    {
        $user = $this->createIamUser('iam_sandbox@kreavana.id');
        $token = JWTAuth::fromUser($user);

        JWTAuth::setToken($token);
        $this->assertNotNull(app('tymon.jwt.auth')->getToken());

        $sandbox = clone $this->app;
        $nextRequest = Request::create('/api/v1/auth/me', 'GET');
        $listener = new FlushOctaneAuthState();

        $listener->handle(new RequestReceived($this->app, $sandbox, $nextRequest));
        $jwtAuthDuringRequest = $sandbox->make('tymon.jwt.auth');
        $jwtDuringRequest = $sandbox->make('tymon.jwt');
        $this->assertNull($jwtAuthDuringRequest->getToken());
        $this->assertNull($jwtDuringRequest->getToken());

        $listener->handle(new RequestTerminated($this->app, $sandbox, $nextRequest, new Response()));
        $this->assertNotSame($jwtAuthDuringRequest, $sandbox->make('tymon.jwt.auth'));
        $this->assertNotSame($jwtDuringRequest, $sandbox->make('tymon.jwt'));
    }

    public function test_trusted_proxies_accepts_loopback_nginx_and_rejects_external_ip_spoofing(): void
    {
        Route::get('/api/_test/iam-proxy-probe', function (Request $request) {
            return response()->json([
                'ip' => $request->ip(),
                'secure' => $request->isSecure(),
            ]);
        });

        $loopbackRes = $this->call('GET', '/api/_test/iam-proxy-probe', [], [], [], [
            'REMOTE_ADDR' => '127.0.0.1',
            'HTTP_HOST' => 'auth-dev.kreavana.com',
            'HTTP_X_FORWARDED_FOR' => '198.51.100.12',
            'HTTP_X_FORWARDED_PROTO' => 'https',
        ]);

        $loopbackRes->assertOk()
            ->assertJsonPath('ip', '198.51.100.12')
            ->assertJsonPath('secure', true);

        $spoofRes = $this->call('GET', '/api/_test/iam-proxy-probe', [], [], [], [
            'REMOTE_ADDR' => '203.0.113.99',
            'HTTP_HOST' => 'auth-dev.kreavana.com',
            'HTTP_X_FORWARDED_FOR' => '10.0.0.1',
            'HTTP_X_FORWARDED_PROTO' => 'https',
        ]);

        $spoofRes->assertOk()
            ->assertJsonPath('ip', '203.0.113.99');
    }
}
