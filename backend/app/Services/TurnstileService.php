<?php

namespace App\Services;

use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Str;

class TurnstileService
{
    /**
     * Determine whether Cloudflare Turnstile / Mobile Attestation is enforced.
     *
     * - Production: ALWAYS enforced (fail-closed).
     * - Staging / Local / Testing: enforced when TURNSTILE_ENABLED=true, or automatically
     *   whenever both TURNSTILE_SITE_KEY and TURNSTILE_SECRET_KEY are configured.
     */
    public static function isEnabled(): bool
    {
        if (app()->environment('production')) {
            return true;
        }

        if (app()->environment('testing')) {
            return filter_var(config('turnstile.enabled', false), FILTER_VALIDATE_BOOL)
                && self::hasKeysConfigured();
        }

        $explicit = config('turnstile.enabled');
        if ($explicit !== null && $explicit !== '') {
            if (! filter_var($explicit, FILTER_VALIDATE_BOOL)) {
                return false;
            }

            return self::hasKeysConfigured();
        }

        return self::hasKeysConfigured();
    }

    public static function hasKeysConfigured(): bool
    {
        $siteKey = trim((string) config('turnstile.site_key', ''));
        $secretKey = trim((string) config('turnstile.secret_key', ''));

        return $siteKey !== '' && $secretKey !== '';
    }

    /**
     * Strictly verify incoming request via Cloudflare Turnstile (Web) or
     * cryptographic RS256 Firebase App Check hardware attestation (Android Play Integrity / iOS App Attest).
     *
     * @return array{valid: bool, channel: string, reason: string|null}
     */
    public function verifyRequest(Request $request, string $expectedAction = ''): array
    {
        if (! self::isEnabled()) {
            return ['valid' => true, 'channel' => 'bypass_disabled', 'reason' => null];
        }

        $rawToken = $request->input('cf_turnstile_token')
            ?? $request->input('cf-turnstile-response')
            ?? $request->header('X-Turnstile-Token');

        if (is_string($rawToken) && trim($rawToken) !== '') {
            return $this->verifyTurnstileToken(trim($rawToken), $request, $expectedAction);
        }

        $appCheckToken = $request->header('X-Firebase-AppCheck');
        if (is_string($appCheckToken) && trim($appCheckToken) !== '') {
            return $this->verifyFirebaseAppCheckJwt(trim($appCheckToken), $request);
        }

        return [
            'valid' => false,
            'channel' => 'none',
            'reason' => 'missing_token',
        ];
    }

    /**
     * Verify Cloudflare Turnstile token against siteverify API with:
     * - Strict input length & printable ASCII check
     * - Atomic single-use replay prevention
     * - Hostname allowlist pinning
     * - Action context pinning
     * - Challenge timestamp freshness guard
     *
     * @return array{valid: bool, channel: string, reason: string|null}
     */
    public function verifyTurnstileToken(string $token, Request $request, string $expectedAction = ''): array
    {
        $secretKey = trim((string) config('turnstile.secret_key', ''));
        if ($secretKey === '') {
            Log::critical('TurnstileService: TURNSTILE_SECRET_KEY missing while Turnstile is enabled.');

            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'misconfigured_secret'];
        }

        // Cloudflare documented max token length is 2048 printable ASCII chars
        if (strlen($token) < 10 || strlen($token) > 2048 || ! preg_match('/^[\x21-\x7E]+$/', $token)) {
            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'malformed_token'];
        }

        $maxAge = max(60, (int) config('turnstile.max_token_age_seconds', 300));
        $replayCacheKey = 'turnstile:used:' . hash('sha256', $token);

        if (Cache::has($replayCacheKey)) {
            Log::warning('TurnstileService: Replayed Turnstile token blocked.', [
                'ip' => $request->ip(),
                'expected_action' => $expectedAction,
            ]);

            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'token_replayed'];
        }

        $verifyUrl = (string) config('turnstile.verify_url', 'https://challenges.cloudflare.com/turnstile/v0/siteverify');
        $timeout = max(2, (int) config('turnstile.timeout_seconds', 5));

        try {
            $response = Http::asForm()
                ->acceptJson()
                ->timeout($timeout)
                ->post($verifyUrl, [
                    'secret' => $secretKey,
                    'response' => $token,
                    'remoteip' => (string) $request->ip(),
                    'idempotency_key' => (string) Str::uuid(),
                ]);
        } catch (\Throwable $e) {
            Log::error('TurnstileService: Cloudflare siteverify unreachable (fail-closed).', [
                'ip' => $request->ip(),
                'expected_action' => $expectedAction,
                'error' => $e->getMessage(),
            ]);

            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'provider_unreachable'];
        }

        if (! $response->successful()) {
            Log::warning('TurnstileService: Non-200 response from Cloudflare siteverify.', [
                'ip' => $request->ip(),
                'http_status' => $response->status(),
            ]);

            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'provider_http_error'];
        }

        $payload = $response->json();
        if (! is_array($payload) || ($payload['success'] ?? false) !== true) {
            Log::warning('TurnstileService: Token rejected by Cloudflare.', [
                'ip' => $request->ip(),
                'expected_action' => $expectedAction,
                'error_codes' => $payload['error-codes'] ?? [],
            ]);

            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'rejected_by_cloudflare'];
        }

        // 1. Strict Hostname Pinning
        $allowedHostnames = config('turnstile.allowed_hostnames', []);
        $returnedHostname = strtolower(trim((string) ($payload['hostname'] ?? '')));
        if ($returnedHostname === '' || (! empty($allowedHostnames) && ! in_array($returnedHostname, $allowedHostnames, true))) {
            Log::warning('TurnstileService: Hostname mismatch blocked.', [
                'ip' => $request->ip(),
                'hostname' => $returnedHostname,
                'expected_action' => $expectedAction,
            ]);

            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'hostname_mismatch'];
        }

        // 2. Strict Action Pinning (prevents cross-form token replay e.g. register -> login)
        if ($expectedAction !== '') {
            $returnedAction = trim((string) ($payload['action'] ?? ''));
            if ($returnedAction !== $expectedAction) {
                Log::warning('TurnstileService: Action mismatch blocked.', [
                    'ip' => $request->ip(),
                    'returned_action' => $returnedAction,
                    'expected_action' => $expectedAction,
                ]);

                return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'action_mismatch'];
            }
        }

        // 3. Challenge Timestamp Freshness
        if (! empty($payload['challenge_ts']) && is_string($payload['challenge_ts'])) {
            try {
                $issuedAt = Carbon::parse($payload['challenge_ts'])->getTimestamp();
                if ((time() - $issuedAt) > $maxAge || ($issuedAt - time()) > 60) {
                    return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'token_expired'];
                }
            } catch (\Throwable) {
                return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'invalid_timestamp'];
            }
        }

        // 4. Atomic Single-Use Lock (blocks parallel race-condition replay)
        if (! Cache::add($replayCacheKey, 1, $maxAge + 60)) {
            return ['valid' => false, 'channel' => 'turnstile', 'reason' => 'token_replayed'];
        }

        return ['valid' => true, 'channel' => 'turnstile', 'reason' => null];
    }

    /**
     * Cryptographically verify native Mobile (Android Play Integrity / iOS App Attest)
     * Firebase App Check RS256 JWT against Google's official JWKS endpoint.
     *
     * @return array{valid: bool, channel: string, reason: string|null}
     */
    public function verifyFirebaseAppCheckJwt(string $jwt, Request $request): array
    {
        $projectNumber = trim((string) config('turnstile.firebase_project_number', ''));
        if ($projectNumber === '' || strlen($jwt) > 4096) {
            return ['valid' => false, 'channel' => 'firebase_app_check', 'reason' => 'invalid_appcheck_config'];
        }

        $parts = explode('.', $jwt);
        if (count($parts) !== 3) {
            return ['valid' => false, 'channel' => 'firebase_app_check', 'reason' => 'malformed_jwt'];
        }

        [$headerB64, $payloadB64, $sigB64] = $parts;
        $header = json_decode($this->base64UrlDecode($headerB64), true);
        $claims = json_decode($this->base64UrlDecode($payloadB64), true);
        $signature = $this->base64UrlDecode($sigB64);

        if (! is_array($header) || ! is_array($claims) || $signature === '') {
            return ['valid' => false, 'channel' => 'firebase_app_check', 'reason' => 'malformed_jwt_segments'];
        }

        if (($header['alg'] ?? '') !== 'RS256' || empty($header['kid']) || ! is_string($header['kid'])) {
            return ['valid' => false, 'channel' => 'firebase_app_check', 'reason' => 'unsupported_jwt_alg'];
        }

        $now = time();
        $expectedIssuer = 'https://firebaseappcheck.googleapis.com/' . $projectNumber;
        $expectedAud = 'projects/' . $projectNumber;
        $aud = $claims['aud'] ?? [];
        $audList = is_array($aud) ? $aud : [$aud];

        if (
            ($claims['iss'] ?? '') !== $expectedIssuer
            || ! in_array($expectedAud, $audList, true)
            || empty($claims['sub'])
            || ! is_numeric($claims['exp'] ?? null)
            || (int) $claims['exp'] <= $now
            || (isset($claims['iat']) && is_numeric($claims['iat']) && (int) $claims['iat'] > ($now + 60))
        ) {
            return ['valid' => false, 'channel' => 'firebase_app_check', 'reason' => 'invalid_jwt_claims'];
        }

        $jwks = $this->getFirebaseJwks();
        $pem = $this->findRsaPemForKid($jwks, $header['kid']);
        if ($pem === null) {
            return ['valid' => false, 'channel' => 'firebase_app_check', 'reason' => 'unknown_kid'];
        }

        $verified = openssl_verify(
            $headerB64 . '.' . $payloadB64,
            $signature,
            $pem,
            OPENSSL_ALGO_SHA256
        );

        if ($verified !== 1) {
            Log::warning('TurnstileService: Invalid Firebase App Check signature rejected.', [
                'ip' => $request->ip(),
            ]);

            return ['valid' => false, 'channel' => 'firebase_app_check', 'reason' => 'invalid_signature'];
        }

        return ['valid' => true, 'channel' => 'firebase_app_check', 'reason' => null];
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function getFirebaseJwks(): array
    {
        return Cache::remember('firebase:appcheck:jwks:v1', 21600, function (): array {
            $url = (string) config('turnstile.firebase_jwks_url', 'https://firebaseappcheck.googleapis.com/v1/jwks');
            try {
                $res = Http::acceptJson()->timeout(5)->get($url);
                if ($res->successful() && is_array($res->json('keys'))) {
                    return $res->json('keys');
                }
            } catch (\Throwable $e) {
                Log::warning('TurnstileService: Failed fetching Firebase App Check JWKS.', [
                    'error' => $e->getMessage(),
                ]);
            }

            return [];
        });
    }

    /**
     * @param  array<int, array<string, mixed>>  $keys
     */
    private function findRsaPemForKid(array $keys, string $kid): ?string
    {
        foreach ($keys as $jwk) {
            if (! is_array($jwk)) {
                continue;
            }
            if (($jwk['kid'] ?? '') === $kid && ($jwk['kty'] ?? '') === 'RSA' && ! empty($jwk['n']) && ! empty($jwk['e'])) {
                return $this->jwkRsaToPem((string) $jwk['n'], (string) $jwk['e']);
            }
        }

        return null;
    }

    private function jwkRsaToPem(string $nB64Url, string $eB64Url): ?string
    {
        $modulus = $this->base64UrlDecode($nB64Url);
        $exponent = $this->base64UrlDecode($eB64Url);
        if ($modulus === '' || $exponent === '') {
            return null;
        }

        $modulus = ltrim($modulus, "\x00");
        if ((ord($modulus[0]) & 0x80) !== 0) {
            $modulus = "\x00" . $modulus;
        }

        $exponent = ltrim($exponent, "\x00");
        if ($exponent === '') {
            return null;
        }
        if ((ord($exponent[0]) & 0x80) !== 0) {
            $exponent = "\x00" . $exponent;
        }

        $rsaPublicKey = $this->asn1Sequence(
            $this->asn1Integer($modulus) . $this->asn1Integer($exponent)
        );

        // rsaEncryption OID 1.2.840.113549.1.1.1 + NULL
        $algorithmIdentifier = "\x30\x0d\x06\x09\x2a\x86\x48\x86\xf7\x0d\x01\x01\x01\x05\x00";
        $bitString = "\x03" . $this->asn1Length(strlen($rsaPublicKey) + 1) . "\x00" . $rsaPublicKey;
        $spki = $this->asn1Sequence($algorithmIdentifier . $bitString);

        return "-----BEGIN PUBLIC KEY-----\n"
            . chunk_split(base64_encode($spki), 64, "\n")
            . "-----END PUBLIC KEY-----\n";
    }

    private function asn1Integer(string $bytes): string
    {
        return "\x02" . $this->asn1Length(strlen($bytes)) . $bytes;
    }

    private function asn1Sequence(string $bytes): string
    {
        return "\x30" . $this->asn1Length(strlen($bytes)) . $bytes;
    }

    private function asn1Length(int $length): string
    {
        if ($length < 0x80) {
            return chr($length);
        }

        $temp = ltrim(pack('N', $length), "\x00");

        return chr(0x80 | strlen($temp)) . $temp;
    }

    private function base64UrlDecode(string $input): string
    {
        $remainder = strlen($input) % 4;
        if ($remainder > 0) {
            $input .= str_repeat('=', 4 - $remainder);
        }

        $decoded = base64_decode(strtr($input, '-_', '+/'), true);

        return is_string($decoded) ? $decoded : '';
    }
}
