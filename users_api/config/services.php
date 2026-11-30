<?php

return [
    'iam_clients' => [
        'default_client_id' => env('DEFAULT_CLIENT_ID', 'kreavana_app'),
        'kreavana_secret' => env('USERS_API_CLIENT_SECRET', ''),
        'default_client_secret' => env('DEFAULT_CLIENT_SECRET', ''),
        'edutech_secret' => env('EDUTECH_CLIENT_SECRET', ''),
        'b2b_secret' => env('B2B_CLIENT_SECRET', ''),
        'backend_url' => env('KREAVANA_BACKEND_URL', 'https://dev-api.kreavana.com'),
        'backend_verify_ssl' => env('KREAVANA_BACKEND_VERIFY_SSL'),
    ],
];
