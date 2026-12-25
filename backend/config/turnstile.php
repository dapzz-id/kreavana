<?php

return [
    'enabled' => env('TURNSTILE_ENABLED'),
    'site_key' => env('TURNSTILE_SITE_KEY'),
    'secret_key' => env('TURNSTILE_SECRET_KEY'),
    'verify_url' => env('TURNSTILE_VERIFY_URL', 'https://challenges.cloudflare.com/turnstile/v0/siteverify'),
    'timeout_seconds' => (int) env('TURNSTILE_TIMEOUT_SECONDS', 5),
    'max_token_age_seconds' => (int) env('TURNSTILE_MAX_TOKEN_AGE_SECONDS', 300),
    'allowed_hostnames' => array_values(array_filter(array_map(
        static fn (string $h) => strtolower(trim($h)),
        explode(',', (string) env('TURNSTILE_ALLOWED_HOSTNAMES', 'dev.kreavana.com,dev-v2.kreavana.com,kreavana.com,www.kreavana.com,localhost,127.0.0.1'))
    ))),
    'firebase_project_number' => env('FIREBASE_PROJECT_NUMBER', '1093327579845'),
    'firebase_jwks_url' => env('FIREBASE_APPCHECK_JWKS_URL', 'https://firebaseappcheck.googleapis.com/v1/jwks'),
];
