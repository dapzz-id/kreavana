<?php

namespace App\Services;

use App\Models\IdentityBlacklist;

class IdentityBlacklistService
{
    public static function normalize(string $raw): string
    {
        return preg_replace('/\D+/', '', trim($raw)) ?? '';
    }

    public static function hashIdentifier(string $type, string $raw): string
    {
        $normalized = self::normalize($raw);
        $key = (string) config('app.key');
        return hash_hmac('sha256', strtolower(trim($type)) . ':' . $normalized, $key);
    }

    public static function isBlacklisted(string $type, ?string $raw): bool
    {
        if ($raw === null || trim($raw) === '') {
            return false;
        }
        $normalized = self::normalize($raw);
        if ($normalized === '') {
            return false;
        }
        $hash = self::hashIdentifier($type, $normalized);
        return IdentityBlacklist::where('identifier_type', strtolower(trim($type)))
            ->where('identifier_hash', $hash)
            ->exists();
    }

    public static function blacklist(
        string $type,
        string $raw,
        string $reason,
        ?string $offendingUserId = null,
        ?string $bannedBy = null,
    ): IdentityBlacklist {
        $normalized = self::normalize($raw);
        $hash = self::hashIdentifier($type, $normalized);

        return IdentityBlacklist::firstOrCreate(
            ['identifier_hash' => $hash],
            [
                'identifier_type' => strtolower(trim($type)),
                'reason' => $reason,
                'offending_user_id' => $offendingUserId,
                'banned_by' => $bannedBy,
            ]
        );
    }
}
