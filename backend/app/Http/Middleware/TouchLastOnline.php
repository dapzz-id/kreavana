<?php

namespace App\Http\Middleware;

use App\Models\User;
use Carbon\Carbon;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class TouchLastOnline
{
    public function handle(Request $request, Closure $next): Response
    {
        if (!$request->isMethodSafe() || $request->isMethod('GET')) {
            $user = auth('api')->user() ?? $request->user();
            if ($user && !$request->isMethod('OPTIONS') && !$request->isMethod('HEAD')) {
                // Throttle DB write to once per 60s via direct single-column query to minimize PostgreSQL MVCC churn
                $lastOnline = $user->last_online ? Carbon::parse($user->last_online) : null;
                if (!$lastOnline || abs(now()->diffInSeconds($lastOnline)) >= 60) {
                    $now = now();
                    User::whereKey($user->id)->update(['last_online' => $now]);
                    $user->last_online = $now;
                }
            }
        }

        return $next($request);
    }
}
