<?php

namespace Tests\Feature;

use App\Enums\RoleType;
use App\Listeners\FlushOctaneAuthState;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Route;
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

    public function test_sequential_requests_in_same_worker_never_leak_jwt_or_authenticated_user(): void
    {
        $userA = User::factory()->create([
            'name' => 'Alice Creator',
            'username' => 'alice_octane',
            'email' => 'alice_octane@kreavana.id',
            'role' => RoleType::Creator,
            'is_creator_approved' => true,
        ]);

        $userB = User::factory()->create([
            'name' => 'Bob Client',
            'username' => 'bob_octane',
            'email' => 'bob_octane@kreavana.id',
            'role' => RoleType::User,
        ]);

        $tokenA = JWTAuth::fromUser($userA);
        $tokenB = JWTAuth::fromUser($userB);

        // Request 1: Authenticated as User A
        $resA = $this->withHeader('Authorization', 'Bearer ' . $tokenA)
            ->getJson('/api/auth/me');

        $resA->assertOk()
            ->assertJsonPath('data.user.email', 'alice_octane@kreavana.id');

        // Post-request invariant: worker memory must hold zero residual user or token
        $this->assertNull(app('tymon.jwt')->getToken());
        $this->assertNull(app('tymon.jwt.auth')->getToken());

        // Request 2 (SAME container): Unauthenticated guest with NO Authorization header MUST get 401
        $this->flushHeaders();
        $resGuest = $this->getJson('/api/auth/me');
        $resGuest->assertStatus(401);

        // Request 3 (SAME container): Authenticated as User B MUST resolve User B, never User A
        $resB = $this->withHeader('Authorization', 'Bearer ' . $tokenB)
            ->getJson('/api/auth/me');

        $resB->assertOk()
            ->assertJsonPath('data.user.email', 'bob_octane@kreavana.id');
    }

    public function test_flush_octane_auth_state_listener_scrubs_sandbox_and_app_containers(): void
    {
        $user = User::factory()->create([
            'username' => 'sandbox_user',
            'email' => 'sandbox_user@kreavana.id',
            'role' => RoleType::User,
        ]);

        $token = JWTAuth::fromUser($user);
        JWTAuth::setToken($token);
        Auth::guard('api')->setUser($user);

        $this->assertNotNull(app('tymon.jwt.auth')->getToken());
        $this->assertSame($user->id, Auth::guard('api')->id());

        $sandbox = clone $this->app;
        $nextRequest = Request::create('/api/auth/me', 'GET');
        $listener = new FlushOctaneAuthState();

        $listener->handle(new RequestReceived($this->app, $sandbox, $nextRequest));

        $jwtAuthDuringRequest = $sandbox->make('tymon.jwt.auth');
        $jwtDuringRequest = $sandbox->make('tymon.jwt');
        $this->assertNull($jwtAuthDuringRequest->getToken());
        $this->assertNull($jwtDuringRequest->getToken());
        $this->assertNull($sandbox->make('auth')->guard('api')->user());

        $listener->handle(new RequestTerminated($this->app, $sandbox, $nextRequest, new Response()));
        $this->assertNotSame($jwtAuthDuringRequest, $sandbox->make('tymon.jwt.auth'));
        $this->assertNotSame($jwtDuringRequest, $sandbox->make('tymon.jwt'));
    }

    public function test_trusted_proxies_accepts_loopback_nginx_headers_and_blocks_external_ip_spoofing(): void
    {
        Route::middleware('api')->get('/api/_test/octane-proxy-probe', function (Request $request) {
            return response()->json([
                'ip' => $request->ip(),
                'secure' => $request->isSecure(),
            ]);
        });

        // 1. Loopback Nginx reverse proxy (127.0.0.1) forwarding real client IP & HTTPS scheme
        $loopbackRes = $this->call('GET', '/api/_test/octane-proxy-probe', [], [], [], [
            'REMOTE_ADDR' => '127.0.0.1',
            'HTTP_HOST' => 'dev-api.kreavana.com',
            'HTTP_X_FORWARDED_FOR' => '203.0.113.42',
            'HTTP_X_FORWARDED_PROTO' => 'https',
        ]);

        $loopbackRes->assertOk()
            ->assertJsonPath('ip', '203.0.113.42')
            ->assertJsonPath('secure', true);

        // 2. Untrusted external client attempting to spoof X-Forwarded-For MUST be ignored
        $spoofRes = $this->call('GET', '/api/_test/octane-proxy-probe', [], [], [], [
            'REMOTE_ADDR' => '198.51.100.77',
            'HTTP_HOST' => 'dev-api.kreavana.com',
            'HTTP_X_FORWARDED_FOR' => '1.2.3.4',
            'HTTP_X_FORWARDED_PROTO' => 'https',
        ]);

        $spoofRes->assertOk()
            ->assertJsonPath('ip', '198.51.100.77');
    }
}
