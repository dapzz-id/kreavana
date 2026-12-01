<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Cache;

class ClientApp extends Model
{
    use HasFactory, HasUuids;

    protected $fillable = [
        'client_id',
        'client_name',
        'client_secret',
        'redirect_uris',
        'allowed_scopes',
        'is_active',
    ];

    protected $hidden = [
        'client_secret',
    ];

    protected $casts = [
        'allowed_scopes' => 'array',
        'is_active' => 'boolean',
    ];

    protected static function booted(): void
    {
        $flush = static function (self $app): void {
            Cache::forget(self::cacheKey((string) $app->client_id));
            $orig = $app->getOriginal('client_id');
            if (is_string($orig) && $orig !== '') {
                Cache::forget(self::cacheKey($orig));
            }
        };

        static::saved($flush);
        static::deleted($flush);
    }

    public static function cacheKey(string $clientId): string
    {
        return 'iam_client_app:' . $clientId;
    }

    public static function findActiveCached(string $clientId): ?self
    {
        return Cache::remember(self::cacheKey($clientId), 120, static function () use ($clientId): ?self {
            return static::where('client_id', $clientId)->where('is_active', true)->first();
        });
    }
}
