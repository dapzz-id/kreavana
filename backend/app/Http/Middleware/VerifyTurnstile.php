<?php

namespace App\Http\Middleware;

use App\Services\TurnstileService;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class VerifyTurnstile
{
    public function __construct(private readonly TurnstileService $turnstileService) {}

    /**
     * Enforce strict Cloudflare Turnstile (Web) or Hardware App Check (Mobile) verification.
     */
    public function handle(Request $request, Closure $next, string $expectedAction = ''): Response
    {
        if (! TurnstileService::isEnabled()) {
            return $next($request);
        }

        $result = $this->turnstileService->verifyRequest($request, $expectedAction);

        if (! $result['valid']) {
            $status = $result['reason'] === 'provider_unreachable' ? 503 : 422;
            $message = match ($result['reason']) {
                'missing_token' => 'Verifikasi keamanan anti-bot (Cloudflare Turnstile) wajib diselesaikan terlebih dahulu.',
                'token_replayed', 'token_expired' => 'Sesi verifikasi keamanan telah kedaluwarsa. Silakan ulangi verifikasi.',
                'provider_unreachable' => 'Layanan verifikasi keamanan sedang sibuk. Silakan coba sesaat lagi.',
                default => 'Verifikasi keamanan anti-bot tidak valid. Silakan muat ulang tantangan keamanan.',
            };

            return response()->json([
                'status' => false,
                'message' => $message,
                'error_code' => 'turnstile_verification_failed',
                'reason' => $result['reason'],
            ], $status);
        }

        return $next($request);
    }
}
