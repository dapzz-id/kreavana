<?php

namespace App\Listeners;

use Illuminate\Contracts\Container\Container;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Facade;
use Laravel\Octane\Events\RequestTerminated;

class FlushOctaneAuthState
{
    /**
     * Stateful JWT & Auth bindings that must never bleed across Octane requests.
     *
     * @var list<string>
     */
    private const JWT_STATEFUL_BINDINGS = [
        'tymon.jwt',
        'tymon.jwt.auth',
        'tymon.jwt.parser',
        'tymon.jwt.provider.auth',
        'tymon.jwt.claim.factory',
        'tymon.jwt.payload.factory',
    ];

    /**
     * Reset all per-request Auth guards, Facade caches, and Tymon JWT singleton state.
     */
    public function handle(object $event): void
    {
        foreach (['auth', 'auth.driver', ...self::JWT_STATEFUL_BINDINGS] as $accessor) {
            Facade::clearResolvedInstance($accessor);
        }

        $isTerminating = $event instanceof RequestTerminated;
        $request = (!$isTerminating && isset($event->request) && $event->request instanceof Request)
            ? $event->request
            : null;

        $containers = array_filter([
            $event->sandbox ?? null,
            $event->app ?? null,
        ], static fn ($c) => $c instanceof Container);

        foreach ($containers as $container) {
            $this->flushContainerAuthState($container, $request, $isTerminating);
        }
    }

    private function flushContainerAuthState(Container $container, ?Request $request, bool $forgetInstances): void
    {
        $targetRequest = $request ?? Request::create('/', 'GET');

        if ($container->resolved('auth')) {
            $auth = $container->make('auth');
            if (method_exists($auth, 'forgetGuards')) {
                $auth->forgetGuards();
            }
        }

        if ($container->resolved('tymon.jwt.parser')) {
            $parser = $container->make('tymon.jwt.parser');
            if (method_exists($parser, 'setRequest')) {
                $parser->setRequest($targetRequest);
            }
        }

        foreach (['tymon.jwt', 'tymon.jwt.auth'] as $binding) {
            if ($container->resolved($binding)) {
                $jwt = $container->make($binding);
                if (method_exists($jwt, 'setRequest')) {
                    $jwt->setRequest($targetRequest);
                }
                if (method_exists($jwt, 'unsetToken')) {
                    $jwt->unsetToken();
                }
            }
        }

        if ($forgetInstances && method_exists($container, 'forgetInstance')) {
            foreach (self::JWT_STATEFUL_BINDINGS as $binding) {
                $container->forgetInstance($binding);
            }
        }
    }
}
