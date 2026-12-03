<?php

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        channels: __DIR__.'/../routes/channels.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->trustHosts(at: fn () => array_values(array_filter(array_merge(
            [
                '^(.+\.)?kreavana\.com$',
                '^(localhost|127\.0\.0\.1|\[::1\])$',
            ],
            array_map(
                static fn (string $h) => '^(.+\.)?' . preg_quote(trim($h)) . '$',
                array_filter(explode(',', (string) config('app.trusted_hosts', '')))
            )
        ))));

        $middleware->prepend([
            \App\Http\Middleware\EnforceJsonSecurity::class,
            \App\Http\Middleware\ResetRequestAuthState::class,
        ]);

        $middleware->api(append: [
            \App\Http\Middleware\SecurityHeaders::class,
            \App\Http\Middleware\ApiPerformanceBudget::class,
            \App\Http\Middleware\EnsureHttpsForApi::class,
            \App\Http\Middleware\ValidateJti::class,
            \App\Http\Middleware\TouchLastOnline::class,
        ]);

        $middleware->alias([
            'role' => \App\Http\Middleware\RoleMiddleware::class,
            'permission' => \App\Http\Middleware\PermissionMiddleware::class,
            'module' => \App\Http\Middleware\CheckModuleEnabled::class,
            'user.not_suspended' => \App\Http\Middleware\CheckUserSuspended::class,
            'turnstile' => \App\Http\Middleware\VerifyTurnstile::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*'),
        );
        $exceptions->render(function (\Illuminate\Auth\AuthenticationException $e, Request $request) {
            if ($request->is('api/*')) {
                return response()->json([
                    'status' => false,
                    'message' => 'Unauthorized'
                ], 401);
            }
        });

        // Tangkap exception umum dan DB exception agar tidak bocor
        $exceptions->render(function (\Throwable $e, Request $request) {
            if ($request->is('api/*')) {
                // Biarkan error validasi lewat seperti biasa
                if ($e instanceof \Illuminate\Validation\ValidationException) {
                    return null;
                }

                // Let HTTP exceptions pass through (e.g. 404 Not Found, 429 Too Many Attempts)
                if ($e instanceof \Symfony\Component\HttpKernel\Exception\HttpExceptionInterface) {
                    return null;
                }

                $debugMessage = (app()->environment(['local', 'testing']) && config('app.debug'))
                    ? $e->getMessage()
                    : null;

                return response()->json([
                    'status' => false,
                    'message' => 'Terjadi kesalahan internal pada server.',
                    'debug' => $debugMessage,
                ], 500);
            }
        });
    })->create();
