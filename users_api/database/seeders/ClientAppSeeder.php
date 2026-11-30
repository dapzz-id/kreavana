<?php

namespace Database\Seeders;

use App\Models\ClientApp;
use Dotenv\Dotenv;
use Illuminate\Database\Seeder;

class ClientAppSeeder extends Seeder
{
    public function run(): void
    {
        $dotEnvFallback = $this->loadDotEnvFallback();

        $defaultClientId = $this->resolveSetting(
            'services.iam_clients.default_client_id',
            'DEFAULT_CLIENT_ID',
            $dotEnvFallback,
            'kreavana_app'
        );
        $explicitKreavanaSecret = $this->resolveSetting(
            'services.iam_clients.kreavana_secret',
            'USERS_API_CLIENT_SECRET',
            $dotEnvFallback,
            ''
        );
        $rawDefaultSecret = $this->resolveSetting(
            'services.iam_clients.default_client_secret',
            'DEFAULT_CLIENT_SECRET',
            $dotEnvFallback,
            ''
        );
        $edutechSecret = $this->resolveSetting(
            'services.iam_clients.edutech_secret',
            'EDUTECH_CLIENT_SECRET',
            $dotEnvFallback,
            ''
        );
        $b2bSecret = $this->resolveSetting(
            'services.iam_clients.b2b_secret',
            'B2B_CLIENT_SECRET',
            $dotEnvFallback,
            ''
        );

        $kreavanaSecret = $explicitKreavanaSecret !== ''
            ? $explicitKreavanaSecret
            : ($rawDefaultSecret !== '' ? hash('sha256', $rawDefaultSecret) : bin2hex(random_bytes(32)));

        // Ensure both canonical 'kreavana_app' (used by backend default) and any custom DEFAULT_CLIENT_ID
        // (e.g. 'kreavana_dev_app') stay synchronized with USERS_API_CLIENT_SECRET across config:cache deploys.
        $kreavanaClientIds = array_values(array_unique(array_filter([
            'kreavana_app',
            $defaultClientId,
        ])));

        $apps = [];
        foreach ($kreavanaClientIds as $cid) {
            $apps[] = [
                'client_id' => $cid,
                'client_name' => 'Kreavana Creative Ecosystem (Web & Mobile)',
                'client_secret' => $kreavanaSecret,
                'allowed_scopes' => ['openid', 'profile', 'email', 'phone', 'kyc'],
                'is_active' => true,
            ];
        }

        $apps[] = [
            'client_id' => 'ecosystem_edutech',
            'client_name' => 'Future Edutech Platform',
            'client_secret' => $edutechSecret !== '' ? $edutechSecret : bin2hex(random_bytes(32)),
            'allowed_scopes' => ['openid', 'profile', 'email'],
            'is_active' => true,
        ];

        $apps[] = [
            'client_id' => 'ecosystem_b2b_market',
            'client_name' => 'Future B2B Creative Marketplace',
            'client_secret' => $b2bSecret !== '' ? $b2bSecret : bin2hex(random_bytes(32)),
            'allowed_scopes' => ['openid', 'profile', 'email', 'kyc'],
            'is_active' => true,
        ];

        foreach ($apps as $app) {
            $existing = ClientApp::where('client_id', $app['client_id'])->first();
            if (!$existing) {
                ClientApp::create($app);
            } elseif (in_array($app['client_id'], $kreavanaClientIds, true) && $explicitKreavanaSecret !== '') {
                $existing->update([
                    'client_secret' => $explicitKreavanaSecret,
                    'is_active' => true,
                ]);
            }
        }
    }

    /**
     * Read directly from .env file if php artisan migrate --seed runs while a stale config:cache is loaded.
     *
     * @return array<string, string>
     */
    private function loadDotEnvFallback(): array
    {
        $envFile = base_path('.env');
        if (!is_file($envFile) || !is_readable($envFile)) {
            return [];
        }

        try {
            $raw = file_get_contents($envFile);
            return is_string($raw) ? Dotenv::parse($raw) : [];
        } catch (\Throwable) {
            return [];
        }
    }

    /**
     * @param array<string, string> $dotEnvFallback
     */
    private function resolveSetting(string $configKey, string $envKey, array $dotEnvFallback, string $default): string
    {
        $fromConfig = config($configKey);
        if (is_string($fromConfig) && trim($fromConfig) !== '') {
            return trim($fromConfig);
        }

        $fromRuntimeEnv = getenv($envKey);
        if (is_string($fromRuntimeEnv) && trim($fromRuntimeEnv) !== '') {
            return trim($fromRuntimeEnv);
        }

        if (isset($dotEnvFallback[$envKey]) && trim((string) $dotEnvFallback[$envKey]) !== '') {
            return trim((string) $dotEnvFallback[$envKey]);
        }

        return $default;
    }
}
