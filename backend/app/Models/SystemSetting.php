<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Cache;

class SystemSetting extends Model
{
    private const CACHE_KEY = 'system_settings:all_v1';
    private const CACHE_TTL_SECONDS = 300;

    protected $fillable = [
        'key',
        'value',
        'type',
        'group',
    ];

    protected static function booted(): void
    {
        static::saved(static fn () => Cache::forget(self::CACHE_KEY));
        static::deleted(static fn () => Cache::forget(self::CACHE_KEY));
    }

    public static function get(string $key, $default = null)
    {
        $all = Cache::remember(self::CACHE_KEY, self::CACHE_TTL_SECONDS, static function (): array {
            $map = [];
            foreach (static::query()->get(['key', 'value', 'type']) as $row) {
                $map[$row->key] = [
                    'value' => $row->value,
                    'type' => $row->type,
                ];
            }
            return $map;
        });

        if (!array_key_exists($key, $all)) {
            return $default;
        }

        $entry = $all[$key];
        $rawValue = $entry['value'];

        return match ($entry['type']) {
            'boolean', 'bool' => filter_var($rawValue, FILTER_VALIDATE_BOOLEAN),
            'integer', 'int' => (int) $rawValue,
            'float' => (float) $rawValue,
            'json', 'array' => json_decode((string) $rawValue, true) ?? $default,
            default => $rawValue,
        };
    }

    public static function set(string $key, $value, string $group = 'general', ?string $type = null): self
    {
        if ($type === null) {
            if (is_bool($value)) {
                $type = 'boolean';
                $value = $value ? '1' : '0';
            } elseif (is_int($value)) {
                $type = 'integer';
                $value = (string) $value;
            } elseif (is_float($value)) {
                $type = 'float';
                $value = (string) $value;
            } elseif (is_array($value)) {
                $type = 'json';
                $value = json_encode($value);
            } else {
                $type = 'string';
            }
        }

        $record = static::updateOrCreate(
            ['key' => $key],
            [
                'value' => (string) $value,
                'type' => $type,
                'group' => $group,
            ]
        );

        Cache::forget(self::CACHE_KEY);

        return $record;
    }
}
