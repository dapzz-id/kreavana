<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Facades\Cache;

class InstitutionResource extends Model
{
    use HasFactory, HasUuids;

    private const MEMBERS_VERSION_CACHE_KEY = 'institution_members:version';

    protected $fillable = [
        'user_id',
        'resource_type',
        'title',
        'description',
        'status',
        'metadata',
        'published_at',
    ];

    protected $casts = [
        'metadata' => 'array',
        'published_at' => 'datetime',
    ];

    protected static function booted(): void
    {
        $bumpVersion = static function (self $model): void {
            if ($model->resource_type === 'members' || $model->getOriginal('resource_type') === 'members') {
                $next = ((int) Cache::get(self::MEMBERS_VERSION_CACHE_KEY, 1)) + 1;
                Cache::forever(self::MEMBERS_VERSION_CACHE_KEY, $next);
            }
        };

        static::saved($bumpVersion);
        static::deleted($bumpVersion);
    }

    public function owner(): BelongsTo
    {
        return $this->belongsTo(User::class, 'user_id');
    }

    /**
     * Resolve institution staff membership with instant version-invalidated caching
     * to avoid repeated 3-way JSONB scans on every /auth/me and token refresh.
     */
    public static function findCachedMemberRecord(User $user): ?self
    {
        $version = (int) Cache::get(self::MEMBERS_VERSION_CACHE_KEY, 1);
        $cacheKey = "institution_member:v{$version}:{$user->id}";

        $cached = Cache::remember($cacheKey, 300, static function () use ($user): array {
            $record = static::where('resource_type', 'members')
                ->where(function ($q) use ($user) {
                    $q->where('metadata->email', $user->email)
                        ->orWhere('metadata->user_id', $user->id)
                        ->orWhere('metadata->username', $user->username);
                })
                ->first();

            return ['found' => $record !== null, 'attributes' => $record?->getRawOriginal()];
        });

        if (empty($cached['found']) || !is_array($cached['attributes'])) {
            return null;
        }

        $instance = new static();
        $instance->setRawAttributes($cached['attributes'], true);
        $instance->exists = true;
        return $instance;
    }
}
