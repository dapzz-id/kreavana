<?php

use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('iam:purge-expired-sessions', function () {
    $sessionCount = \App\Models\UserSession::where('expires_at', '<', now())
        ->orWhere('is_revoked', true)
        ->delete();

    $challengeCount = \App\Models\MfaLoginChallenge::where('expires_at', '<', now()->subHour())
        ->orWhere(function ($q) {
            $q->whereNotNull('consumed_at')
                ->where('updated_at', '<', now()->subHour());
        })
        ->delete();

    $this->info("Purged {$sessionCount} expired/revoked sessions and {$challengeCount} stale MFA challenges.");
})->purpose('Purge expired/revoked sessions and stale MFA login challenges');

Schedule::command('iam:purge-expired-sessions')->dailyAt('03:15');
