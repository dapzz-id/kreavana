<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\Facade;
use Symfony\Component\HttpFoundation\Response;

class ResetRequestAuthState
{
    /**
     * Defense-in-depth per-request JWT & Auth guard isolation for persistent workers (Laravel Octane).
     */
    public function handle(Request $request, Closure $next): Response
    {
        $this->bindCurrentRequestToJwt($request);

        try {
            return $next($request);
        } finally {
            $this->clearAuthAndJwtState();
        }
    }

    private function bindCurrentRequestToJwt(Request $request): void
    {
        $app = app();

        if ($app->resolved('tymon.jwt.parser')) {
            $parser = $app->make('tymon.jwt.parser');
            if (method_exists($parser, 'setRequest')) {
                $parser->setRequest($request);
            }
        }

        foreach (['tymon.jwt', 'tymon.jwt.auth'] as $binding) {
            if ($app->resolved($binding)) {
                $jwt = $app->make($binding);
                if (method_exists($jwt, 'unsetToken')) {
                    $jwt->unsetToken();
                }
                if (method_exists($jwt, 'setRequest')) {
                    $jwt->setRequest($request);
                }
            }
        }
    }

    private function clearAuthAndJwtState(): void
    {
        $app = app();
        $emptyRequest = Request::create('/', 'GET');

        if ($app->resolved('tymon.jwt.parser')) {
            $parser = $app->make('tymon.jwt.parser');
            if (method_exists($parser, 'setRequest')) {
                $parser->setRequest($emptyRequest);
            }
        }

        foreach (['tymon.jwt', 'tymon.jwt.auth'] as $binding) {
            if ($app->resolved($binding)) {
                $jwt = $app->make($binding);
                if (method_exists($jwt, 'setRequest')) {
                    $jwt->setRequest($emptyRequest);
                }
                if (method_exists($jwt, 'unsetToken')) {
                    $jwt->unsetToken();
                }
            }
        }

        if ($app->resolved('auth')) {
            Auth::forgetGuards();
        }

        foreach ([
            'auth',
            'auth.driver',
            'tymon.jwt',
            'tymon.jwt.auth',
            'tymon.jwt.parser',
            'tymon.jwt.payload.factory',
        ] as $accessor) {
            Facade::clearResolvedInstance($accessor);
        }
    }
}
